#include "StudioController.h"

#include <QApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QThread>
#include <QTimer>

#include <algorithm>
#include <cmath>
#include <iterator>


Q_DECLARE_LOGGING_CATEGORY(lcStudioSynth)

void StudioController::startEngine()
{
    if (m_synth) {
        setStatus("Motor já está ativo");
        return;
    }

    m_settings = new_fluid_settings();
    if (!m_settings) {
        reportError(QStringLiteral("Falha ao iniciar o motor"),
                    QStringLiteral("Não foi possível criar as configurações do FluidSynth."));
        return;
    }

    fluid_settings_setnum(m_settings, "synth.sample-rate", 44100.0);
    fluid_settings_setint(m_settings, "synth.polyphony", 512);
    fluid_settings_setint(m_settings, "synth.midi-channels", 256);
    fluid_settings_setnum(m_settings, "synth.gain", m_masterVolume);

    m_synth = new_fluid_synth(m_settings);
    if (!m_synth) {
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        reportError(QStringLiteral("Falha ao iniciar o motor"),
                    QStringLiteral("Não foi possível criar a instância do sintetizador."));
        emit engineRunningChanged();
        return;
    }

    m_audioFx.setSynth(m_synth);
    m_audioFx.reset();

    // Toda a configuração do sintetizador e do mixer ocorre antes de iniciar
    // a thread de áudio do driver, evitando alterações concorrentes no arranque.
    fluid_synth_reverb_on(m_synth, -1, m_reverb ? 1 : 0);
    fluid_synth_chorus_on(m_synth, -1, m_chorus ? 1 : 0);
    applyEffectParameters();
    applyAllTrackMix();

    m_audio = new_fluid_audio_driver2(m_settings, &AudioFxProcessor::audioCallback, &m_audioFx);
    if (!m_audio) {
        m_audioFx.setSynth(nullptr);
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        reportError(QStringLiteral("Falha ao iniciar o áudio"),
                    QStringLiteral("Não foi possível abrir o backend de áudio padrão."));
        emit engineRunningChanged();
        return;
    }

    m_audioMeterTimer->start();
    m_midiInputRunning = openMidiInput();
    emit midiInputRunningChanged();

    qCInfo(lcStudioSynth) << "Motor FluidSynth iniciado:" << fluid_version_str();
    setStatus(QString("Motor ativo · FluidSynth %1 · MIDI %2")
                  .arg(QString::fromLatin1(fluid_version_str()))
                  .arg(m_midiInputRunning ? "ALSA habilitado" : "indisponível"));
    emit engineRunningChanged();

    if (m_hasPendingSession && !m_restoringSession) {
        const QJsonObject session = m_pendingSessionDocument;
        restoreSessionDocument(session);
    }
}

void StudioController::stopEngine()
{
    qCInfo(lcStudioSynth) << "Encerrando motor FluidSynth";
    if (m_synth) {
        if (m_sessionSaveTimer)
            m_sessionSaveTimer->stop();
        saveLastSession();
    }
    if (m_audioMeterTimer)
        m_audioMeterTimer->stop();
    closeMidiInput();
    if (m_synth) {
        for (int channel = 0; channel < 256; ++channel)
            fluid_synth_all_sounds_off(m_synth, channel);
        if (m_audio)
            QThread::msleep(80);
    }
    if (m_midiInputRunning) {
        m_midiInputRunning = false;
        emit midiInputRunningChanged();
    }

    if (m_audio) {
        delete_fluid_audio_driver(m_audio);
        m_audio = nullptr;
    }
    m_audioFx.setSynth(nullptr);
    m_audioFx.reset();
    if (m_synth) {
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
    }
    if (m_settings) {
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
    }

    m_soundFontId = -1;
    m_soundFonts.clear();
    m_soundFontPaths.clear();
    m_soundFontIds.clear();
    m_presets.clear();
    m_activeSoundFont.clear();
    m_recentMidiEvents.clear();
    emit recentMidiEventsChanged();

    for (Track &track : m_tracks)
        track.layers.clear();
    scheduleTracksChanged();

    emit soundFontsChanged();
    emit presetsChanged();
    setStatus("Motor parado");
    emit engineRunningChanged();
}

void StudioController::chooseSoundFont()
{
    QWidget *parentWindow = QApplication::activeWindow();
    const QString path = QFileDialog::getOpenFileName(
        parentWindow,
        "Selecionar SoundFont",
        QDir::homePath(),
        "SoundFonts (*.sf2 *.sf3);;Todos os arquivos (*)");
    if (!path.isEmpty())
        loadSoundFont(path);
}

bool StudioController::loadSoundFont(const QString &path)
{
    if (!m_synth)
        startEngine();
    if (!m_synth)
        return false;

    const QFileInfo fileInfo(path);
    if (!fileInfo.exists() || !fileInfo.isFile()) {
        reportError(QStringLiteral("SoundFont não encontrado"), path);
        return false;
    }

    const QString canonicalPath = fileInfo.canonicalFilePath();
    const int existingIndex = m_soundFontPaths.indexOf(canonicalPath);
    if (existingIndex >= 0) {
        activateSoundFont(m_soundFonts.value(existingIndex));
        return true;
    }

    const int soundFontId = fluid_synth_sfload(m_synth, canonicalPath.toUtf8().constData(), 0);
    if (soundFontId < 0) {
        reportError(QStringLiteral("Falha ao carregar SoundFont"),
                    QStringLiteral("O FluidSynth não conseguiu carregar o arquivo selecionado."));
        return false;
    }

    m_soundFontId = soundFontId;
    m_activeSoundFont = fileInfo.fileName();
    m_soundFontPaths.append(canonicalPath);
    m_soundFontIds.append(soundFontId);
    m_soundFonts.append(m_activeSoundFont);

    refreshPresets();
    emit soundFontsChanged();
    scheduleSessionSave();
    qCInfo(lcStudioSynth) << "SoundFont carregado:" << canonicalPath;
    setStatus("SoundFont carregado: " + m_activeSoundFont);
    return true;
}

void StudioController::activateSoundFont(const QString &name)
{
    const int index = m_soundFonts.indexOf(name);
    if (index < 0 || index >= m_soundFontIds.size())
        return;
    m_soundFontId = m_soundFontIds.at(index);
    m_activeSoundFont = m_soundFonts.at(index);
    refreshPresets();
    emit soundFontsChanged();
    scheduleSessionSave();
    setStatus("SoundFont ativo: " + m_activeSoundFont);
}

void StudioController::refreshPresets()
{
    m_presets.clear();
    if (m_synth && m_soundFontId >= 0) {
        fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, m_soundFontId);
        if (soundFont) {
            fluid_sfont_iteration_start(soundFont);
            fluid_preset_t *preset = nullptr;
            while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
                m_presets.append(
                    QString("%1 · Banco %2 · Programa %3")
                        .arg(QString::fromUtf8(fluid_preset_get_name(preset)))
                        .arg(fluid_preset_get_banknum(preset))
                        .arg(fluid_preset_get_num(preset)));
            }
        }
    }
    emit presetsChanged();
}

QStringList StudioController::presetsForSoundFont(const QString &name) const
{
    QStringList result;
    if (!m_synth)
        return result;
    const int soundFontIndex = m_soundFonts.indexOf(name);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size())
        return result;

    fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, m_soundFontIds.at(soundFontIndex));
    if (!soundFont)
        return result;

    fluid_sfont_iteration_start(soundFont);
    fluid_preset_t *preset = nullptr;
    while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
        result.append(
            QString("%1 · Banco %2 · Programa %3")
                .arg(QString::fromUtf8(fluid_preset_get_name(preset)))
                .arg(fluid_preset_get_banknum(preset))
                .arg(fluid_preset_get_num(preset)));
    }
    return result;
}

void StudioController::setMasterVolume(double value)
{
    m_masterVolume = std::clamp(value, 0.0, 1.0);
    if (m_synth)
        fluid_synth_set_gain(m_synth, static_cast<float>(m_masterVolume));
    emit masterVolumeChanged();
    scheduleSessionSave();
}

void StudioController::setAudioFxParameter(const QString &name, double value)
{
    m_audioFx.setParameter(name, value);
    emit audioFxChanged();
    scheduleSessionSave();
}

void StudioController::setAudioFxEnabled(const QString &name, bool enabled)
{
    m_audioFx.setEnabled(name, enabled);
    emit audioFxChanged();
    scheduleSessionSave();
}

void StudioController::setEffects(bool reverb, bool chorus)
{
    m_reverb = reverb;
    m_chorus = chorus;
    if (m_synth) {
        fluid_synth_reverb_on(m_synth, -1, reverb ? 1 : 0);
        fluid_synth_chorus_on(m_synth, -1, chorus ? 1 : 0);
    }
    emit effectsChanged();
    scheduleSessionSave();
}

void StudioController::resetEffects()
{
    m_reverb = true;
    m_chorus = true;
    m_reverbRoomSize = 0.2;
    m_reverbDamping = 0.0;
    m_reverbWidth = 100.0;
    m_reverbLevel = 0.9;
    m_chorusVoices = 3;
    m_chorusLevel = 0.6;
    m_chorusSpeed = 0.2;
    m_chorusDepth = 4.25;
    m_chorusType = FLUID_CHORUS_MOD_SINE;

    if (m_synth) {
        fluid_synth_reverb_on(m_synth, -1, 1);
        fluid_synth_chorus_on(m_synth, -1, 1);
    }
    applyEffectParameters();
    emit effectsChanged();
    scheduleSessionSave();
    setStatus(QStringLiteral("Reverb e Chorus restaurados aos valores padrão"));
}

void StudioController::resetAudioFx()
{
    m_audioFx.resetParameters();
    emit audioFxChanged();
    scheduleSessionSave();
    setStatus(QStringLiteral("Processamento master restaurado aos valores padrão"));
}

void StudioController::applyEffectParameters()
{
    if (!m_synth)
        return;

    fluid_synth_set_reverb_group_roomsize(m_synth, -1, m_reverbRoomSize);
    fluid_synth_set_reverb_group_damp(m_synth, -1, m_reverbDamping);
    fluid_synth_set_reverb_group_width(m_synth, -1, m_reverbWidth);
    fluid_synth_set_reverb_group_level(m_synth, -1, m_reverbLevel);

    fluid_synth_set_chorus_group_nr(m_synth, -1, m_chorusVoices);
    fluid_synth_set_chorus_group_level(m_synth, -1, m_chorusLevel);
    fluid_synth_set_chorus_group_speed(m_synth, -1, m_chorusSpeed);
    fluid_synth_set_chorus_group_depth(m_synth, -1, m_chorusDepth);
    fluid_synth_set_chorus_group_type(m_synth, -1, m_chorusType);
}

void StudioController::setReverbParameters(double roomSize, double damping,
                                           double width, double level)
{
    if (!std::isfinite(roomSize) || !std::isfinite(damping) ||
        !std::isfinite(width) || !std::isfinite(level))
        return;

    m_reverbRoomSize = std::clamp(roomSize, 0.0, 1.0);
    m_reverbDamping = std::clamp(damping, 0.0, 1.0);
    m_reverbWidth = std::clamp(width, 0.0, 100.0);
    m_reverbLevel = std::clamp(level, 0.0, 1.0);
    applyEffectParameters();
    emit effectsChanged();
    scheduleSessionSave();
}

void StudioController::setChorusParameters(int voices, double level, double speed,
                                           double depth, int type)
{
    if (!std::isfinite(level) || !std::isfinite(speed) || !std::isfinite(depth))
        return;

    m_chorusVoices = std::clamp(voices, 0, 99);
    m_chorusLevel = std::clamp(level, 0.0, 10.0);
    m_chorusSpeed = std::clamp(speed, 0.1, 5.0);
    m_chorusDepth = std::clamp(depth, 0.0, 21.0);
    m_chorusType = std::clamp(type, 0, 1);
    applyEffectParameters();
    emit effectsChanged();
    scheduleSessionSave();
}
