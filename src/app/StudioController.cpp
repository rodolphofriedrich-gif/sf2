#include "StudioController.h"

#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>

#include <algorithm>
#include <cmath>
#include <iterator>

namespace {
constexpr int MidiNoteOff = 0x80;
constexpr int MidiNoteOn = 0x90;
constexpr int MidiControlChange = 0xB0;
constexpr int MidiPitchBend = 0xE0;
}

StudioController::StudioController(QObject *parent)
    : QObject(parent)
{
    connect(this, &StudioController::midiEventReceived, this,
            [this](int type, int channel, int data1, int data2) {
                switch (type) {
                case MidiNoteOn: noteOn(channel, data1, data2); break;
                case MidiNoteOff: noteOff(channel, data1); break;
                case MidiControlChange: controlChange(channel, data1, data2); break;
                case MidiPitchBend: pitchBend(channel, data1); break;
                default: break; // Program Change não substitui as camadas escolhidas no mixer.
                }
            }, Qt::QueuedConnection);

    for (int i = 0; i < 16; ++i) {
        m_volumes[i] = 0.8;
        m_pans[i] = 0.5;
        m_mutes[i] = false;
        m_solos[i] = false;
        m_programs[i] = 0;
        m_channelSoundFontIds[i] = -1;
        m_channelBanks[i] = 0;
        m_channelPresetNumbers[i] = 0;
        m_channelSoundFontNames[i].clear();
        m_channelPresetNames[i].clear();
    }
}

int StudioController::handleMidiEvent(void *data, fluid_midi_event_t *event)
{
    if (!data || !event)
        return FLUID_FAILED;

    auto *self = static_cast<StudioController *>(data);
    const int type = fluid_midi_event_get_type(event);
    const int channel = fluid_midi_event_get_channel(event);
    if (channel < 0 || channel > 15)
        return FLUID_FAILED;

    switch (type) {
    case MidiNoteOn:
        emit self->midiEventReceived(type, channel,
                                     fluid_midi_event_get_key(event),
                                     fluid_midi_event_get_velocity(event));
        return FLUID_OK;
    case MidiNoteOff:
        emit self->midiEventReceived(type, channel,
                                     fluid_midi_event_get_key(event), 0);
        return FLUID_OK;
    case MidiControlChange:
        emit self->midiEventReceived(type, channel,
                                     fluid_midi_event_get_control(event),
                                     fluid_midi_event_get_value(event));
        return FLUID_OK;
    case MidiPitchBend:
        emit self->midiEventReceived(type, channel,
                                     fluid_midi_event_get_pitch(event), 0);
        return FLUID_OK;
    default:
        return FLUID_OK;
    }
}

StudioController::~StudioController()
{
    stopEngine();
}

QVariantList StudioController::channels() const
{
    QVariantList result;
    result.reserve(16);
    for (int i = 0; i < 16; ++i) {
        QVariantMap channel;
        channel.insert("volume", m_volumes[i]);
        channel.insert("pan", m_pans[i]);
        channel.insert("muted", m_mutes[i]);
        channel.insert("solo", m_solos[i]);
        channel.insert("program", m_programs[i]);
        channel.insert("soundFont", m_channelSoundFontNames[i]);
        channel.insert("preset", m_channelPresetNames[i]);
        channel.insert("layerCount", m_channelLayers[i].size());
        QVariantList layers;
        for (const auto &layer : m_channelLayers[i]) {
            QVariantMap item;
            item.insert("soundFont", layer.soundFontName);
            item.insert("preset", layer.presetName);
            layers.append(item);
        }
        channel.insert("layers", layers);
        result.append(channel);
    }
    return result;
}

int StudioController::allocateSynthChannel() const
{
    if (!m_synth) return -1;
    for (int candidate = 16; candidate < 256; ++candidate) {
        bool used = false;
        for (int logical = 0; logical < 16 && !used; ++logical)
            for (const auto &layer : m_channelLayers[logical])
                if (layer.synthChannel == candidate) { used = true; break; }
        if (!used) return candidate;
    }
    return -1;
}

void StudioController::setStatus(const QString &message)
{
    if (m_status == message)
        return;

    m_status = message;
    emit statusChanged();
}

void StudioController::startEngine()
{
    if (m_synth) {
        setStatus("Motor já está ativo");
        return;
    }

    m_settings = new_fluid_settings();
    if (!m_settings) {
        setStatus("Falha ao criar configurações FluidSynth");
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
        setStatus("Falha ao criar sintetizador");
        emit engineRunningChanged();
        return;
    }

    m_audio = new_fluid_audio_driver(m_settings, m_synth);
    if (!m_audio) {
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        setStatus("Não foi possível abrir o backend de áudio padrão");
        emit engineRunningChanged();
        return;
    }

    fluid_synth_set_reverb_on(m_synth, m_reverb ? 1 : 0);
    fluid_synth_set_chorus_on(m_synth, m_chorus ? 1 : 0);

    // O driver ALSA Sequencer conecta automaticamente as fontes MIDI disponíveis.
    fluid_settings_setint(m_settings, "midi.autoconnect", 1);
    fluid_settings_setstr(m_settings, "midi.portname", "FluidSynth Studio");
    m_midi = new_fluid_midi_driver(m_settings, &StudioController::handleMidiEvent, this);
    m_midiInputRunning = (m_midi != nullptr);
    emit midiInputRunningChanged();

    for (int channel = 0; channel < 16; ++channel) {
        setChannelVolume(channel, m_volumes[channel]);
        setChannelPan(channel, m_pans[channel]);
    }

    setStatus(QString("Motor ativo · FluidSynth %1 · MIDI %2")
                  .arg(QString::fromLatin1(fluid_version_str()))
                  .arg(m_midiInputRunning ? "ALSA habilitado" : "indisponível"));
    emit engineRunningChanged();
}

void StudioController::stopEngine()
{
    // Encerra a thread de entrada antes de destruir o sintetizador.
    if (m_midi) {
        delete_fluid_midi_driver(m_midi);
        m_midi = nullptr;
    }
    if (m_midiInputRunning) {
        m_midiInputRunning = false;
        emit midiInputRunningChanged();
    }

    if (m_audio) {
        delete_fluid_audio_driver(m_audio);
        m_audio = nullptr;
    }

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
    for (int channel = 0; channel < 16; ++channel) {
        m_channelLayers[channel].clear();
        m_programs[channel] = 0;
        m_channelSoundFontIds[channel] = -1;
        m_channelBanks[channel] = 0;
        m_channelPresetNumbers[channel] = 0;
        m_channelSoundFontNames[channel].clear();
        m_channelPresetNames[channel].clear();
    }
    emit channelsChanged();

    emit soundFontsChanged();
    emit presetsChanged();
    setStatus("Motor parado");
    emit engineRunningChanged();
}

void StudioController::chooseSoundFont()
{
    const QString path = QFileDialog::getOpenFileName(
        nullptr,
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
        setStatus("Arquivo SoundFont não encontrado");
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
        setStatus("Não foi possível carregar o SoundFont");
        return false;
    }

    m_soundFontId = soundFontId;
    m_activeSoundFont = fileInfo.fileName();
    m_soundFontPaths.append(canonicalPath);
    m_soundFontIds.append(soundFontId);
    m_soundFonts.append(m_activeSoundFont);

    refreshPresets();
    emit soundFontsChanged();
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

void StudioController::selectPreset(int channel, int presetIndex)
{
    selectPreset(channel, m_activeSoundFont, presetIndex);
}

void StudioController::selectPreset(int channel, const QString &soundFontName, int presetIndex)
{
    if (!m_synth || channel < 0 || channel > 15 || soundFontName.isEmpty()) {
        setStatus("Selecione um SoundFont e um canal MIDI válidos");
        return;
    }

    const int soundFontIndex = m_soundFonts.indexOf(soundFontName);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size()) {
        setStatus("SoundFont selecionado não está carregado");
        return;
    }

    const int soundFontId = m_soundFontIds.at(soundFontIndex);
    fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, soundFontId);
    if (!soundFont)
        return;

    fluid_sfont_iteration_start(soundFont);
    fluid_preset_t *preset = nullptr;
    int index = 0;
    while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
        if (index++ != presetIndex)
            continue;

        const int bank = fluid_preset_get_banknum(preset);
        const int program = fluid_preset_get_num(preset);
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0) {
            setStatus("Limite de camadas de instrumentos atingido (240)");
            return;
        }
        if (fluid_synth_program_select(m_synth, synthChannel, soundFontId, bank, program) != FLUID_OK) {
            setStatus("O FluidSynth não conseguiu atribuir o preset à nova camada");
            return;
        }
        InstrumentLayer layer;
        layer.synthChannel = synthChannel;
        layer.soundFontId = soundFontId;
        layer.bank = bank;
        layer.program = program;
        layer.soundFontName = soundFontName;
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
        m_channelLayers[channel].append(layer);
        m_programs[channel] = program;
        m_channelSoundFontIds[channel] = soundFontId;
        m_channelBanks[channel] = bank;
        m_channelPresetNumbers[channel] = program;
        QStringList names;
        QStringList fonts;
        for (const auto &item : m_channelLayers[channel]) {
            names.append(item.presetName);
            if (!fonts.contains(item.soundFontName)) fonts.append(item.soundFontName);
        }
        m_channelSoundFontNames[channel] = fonts.join(" + ");
        m_channelPresetNames[channel] = names.join(" + ");
        setChannelVolume(channel, m_volumes[channel]);
        setChannelPan(channel, m_pans[channel]);
        emit channelsChanged();
        setStatus(QString("%1 camada(s) atribuída(s) ao canal MIDI %2").arg(m_channelLayers[channel].size()).arg(channel + 1));
        return;
    }

    setStatus("Preset não encontrado no SoundFont selecionado");
}

void StudioController::setChannelVolume(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;

    m_volumes[channel] = std::clamp(value, 0.0, 1.0);
    emit channelsChanged();
    if (!m_synth)
        return;

    const bool anySolo = std::any_of(
        std::begin(m_solos),
        std::end(m_solos),
        [](bool solo) { return solo; });

    const double effectiveGain =
        (m_mutes[channel] || (anySolo && !m_solos[channel]))
            ? 0.0
            : m_volumes[channel];

    const int midiVolume = static_cast<int>(std::lround(effectiveGain * 127.0));
    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_cc(m_synth, channel, 7, midiVolume);
    } else {
        for (const auto &layer : m_channelLayers[channel])
            fluid_synth_cc(m_synth, layer.synthChannel, 7, midiVolume);
    }
}

void StudioController::setMasterVolume(double value)
{
    m_masterVolume = std::clamp(value, 0.0, 1.0);
    if (m_synth)
        fluid_synth_set_gain(m_synth, static_cast<float>(m_masterVolume));
    emit masterVolumeChanged();
}

void StudioController::setChannelPan(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;

    m_pans[channel] = std::clamp(value, 0.0, 1.0);
    emit channelsChanged();
    if (m_synth) {
        if (m_channelLayers[channel].isEmpty())
            fluid_synth_cc(m_synth, channel, 10, static_cast<int>(std::lround(m_pans[channel] * 127.0)));
        else
            for (const auto &layer : m_channelLayers[channel])
                fluid_synth_cc(m_synth, layer.synthChannel, 10, static_cast<int>(std::lround(m_pans[channel] * 127.0)));
    }
}

void StudioController::setChannelMute(int channel, bool muted)
{
    if (channel < 0 || channel > 15)
        return;

    m_mutes[channel] = muted;
    for (int i = 0; i < 16; ++i)
        setChannelVolume(i, m_volumes[i]);
}

void StudioController::setChannelSolo(int channel, bool solo)
{
    if (channel < 0 || channel > 15)
        return;

    if (solo) {
        for (int i = 0; i < 16; ++i)
            m_solos[i] = (i == channel);
    } else {
        m_solos[channel] = false;
    }
    for (int i = 0; i < 16; ++i)
        setChannelVolume(i, m_volumes[i]);
    emit channelsChanged();
}

void StudioController::removeChannelLayer(int channel, int layerIndex)
{
    if (!m_synth || channel < 0 || channel > 15 || layerIndex < 0 || layerIndex >= m_channelLayers[channel].size()) return;
    const int synthChannel = m_channelLayers[channel].at(layerIndex).synthChannel;
    fluid_synth_all_sounds_off(m_synth, synthChannel);
    m_channelLayers[channel].removeAt(layerIndex);
    QStringList names, fonts;
    for (const auto &layer : m_channelLayers[channel]) {
        names.append(layer.presetName);
        if (!fonts.contains(layer.soundFontName)) fonts.append(layer.soundFontName);
    }
    m_channelPresetNames[channel] = names.join(" + ");
    m_channelSoundFontNames[channel] = fonts.join(" + ");
    m_programs[channel] = m_channelLayers[channel].isEmpty() ? 0 : m_channelLayers[channel].last().program;
    emit channelsChanged();
    setStatus(QString("Camada removida do canal MIDI %1").arg(channel + 1));
}

void StudioController::noteOn(int channel, int key, int velocity)
{
    if (!m_synth || channel < 0 || channel > 15 || key < 0 || key > 127) return;
    const int v = std::clamp(velocity, 0, 127);
    if (v == 0) { noteOff(channel, key); return; }
    if (m_channelLayers[channel].isEmpty()) { fluid_synth_noteon(m_synth, channel, key, v); return; }
    for (const auto &layer : m_channelLayers[channel]) fluid_synth_noteon(m_synth, layer.synthChannel, key, v);
}

void StudioController::noteOff(int channel, int key)
{
    if (!m_synth || channel < 0 || channel > 15 || key < 0 || key > 127) return;
    if (m_channelLayers[channel].isEmpty()) { fluid_synth_noteoff(m_synth, channel, key); return; }
    for (const auto &layer : m_channelLayers[channel]) fluid_synth_noteoff(m_synth, layer.synthChannel, key);
}

void StudioController::controlChange(int channel, int controller, int value)
{
    if (!m_synth || channel < 0 || channel > 15 ||
        controller < 0 || controller > 127 || value < 0 || value > 127)
        return;

    // CC7 e CC10 passam pelo mixer para respeitar mute, solo e os valores exibidos.
    if (controller == 7) {
        setChannelVolume(channel, value / 127.0);
        return;
    }
    if (controller == 10) {
        setChannelPan(channel, value / 127.0);
        return;
    }

    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_cc(m_synth, channel, controller, value);
        return;
    }
    for (const auto &layer : m_channelLayers[channel])
        fluid_synth_cc(m_synth, layer.synthChannel, controller, value);
}

void StudioController::pitchBend(int channel, int value)
{
    if (!m_synth || channel < 0 || channel > 15 || value < 0 || value > 16383) return;
    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_pitch_bend(m_synth, channel, value);
        return;
    }
    for (const auto &layer : m_channelLayers[channel])
        fluid_synth_pitch_bend(m_synth, layer.synthChannel, value);
}

void StudioController::setEffects(bool reverb, bool chorus)
{
    m_reverb = reverb;
    m_chorus = chorus;

    if (m_synth) {
        fluid_synth_set_reverb_on(m_synth, reverb ? 1 : 0);
        fluid_synth_set_chorus_on(m_synth, chorus ? 1 : 0);
    }

    emit effectsChanged();
}

QString StudioController::scenesDirectory() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/scenes";
}

QStringList StudioController::scenes() const
{
    QDir directory(scenesDirectory());
    QStringList result;

    for (const QString &file : directory.entryList({"*.json"}, QDir::Files))
        result << QFileInfo(file).completeBaseName();

    return result;
}

QJsonObject StudioController::captureScene() const
{
    QJsonObject scene;
    scene["soundFont"] = m_activeSoundFont;
    scene["reverb"] = m_reverb;
    scene["chorus"] = m_chorus;
    scene["masterVolume"] = m_masterVolume;

    QJsonArray volumes;
    QJsonArray pans;
    QJsonArray mutes;
    QJsonArray solos;
    QJsonArray programs;
    QJsonArray channelLayers;

    for (int i = 0; i < 16; ++i) {
        volumes.append(m_volumes[i]);
        pans.append(m_pans[i]);
        mutes.append(m_mutes[i]);
        solos.append(m_solos[i]);
        programs.append(m_programs[i]);
        QJsonArray layers;
        for (const auto &layer : m_channelLayers[i]) {
            QJsonObject item;
            item["soundFont"] = layer.soundFontName;
            item["bank"] = layer.bank;
            item["program"] = layer.program;
            layers.append(item);
        }
        channelLayers.append(layers);
    }

    scene["channelLayers"] = channelLayers;
    scene["volumes"] = volumes;
    scene["pans"] = pans;
    scene["mutes"] = mutes;
    scene["solos"] = solos;
    scene["programs"] = programs;
    return scene;
}

void StudioController::saveScene(const QString &name)
{
    const QString trimmedName = name.trimmed();
    if (trimmedName.isEmpty()) {
        setStatus("Informe o nome da cena");
        return;
    }

    if (trimmedName.contains('/') || trimmedName.contains('\\')) {
        setStatus("Nome de cena inválido");
        return;
    }

    QDir().mkpath(scenesDirectory());
    QFile file(scenesDirectory() + "/" + trimmedName + ".json");

    if (!file.open(QIODevice::WriteOnly)) {
        setStatus("Falha ao salvar cena");
        return;
    }

    file.write(QJsonDocument(captureScene()).toJson(QJsonDocument::Indented));
    file.close();
    emit scenesChanged();
    setStatus("Cena salva: " + trimmedName);
}

void StudioController::applyScene(const QJsonObject &scene)
{
    setEffects(scene["reverb"].toBool(true), scene["chorus"].toBool(true));
    setMasterVolume(scene["masterVolume"].toDouble(m_masterVolume));

    const QJsonArray volumes = scene["volumes"].toArray();
    const QJsonArray pans = scene["pans"].toArray();
    const QJsonArray mutes = scene["mutes"].toArray();
    const QJsonArray solos = scene["solos"].toArray();
    const QJsonArray programs = scene["programs"].toArray();
    const QJsonArray savedLayers = scene["channelLayers"].toArray();

    if (m_synth) {
        for (int i = 0; i < 16; ++i) {
            for (const auto &layer : m_channelLayers[i])
                fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
            m_channelLayers[i].clear();
            m_channelPresetNames[i].clear();
            m_channelSoundFontNames[i].clear();
        }
        for (int i = 0; i < 16 && i < savedLayers.size(); ++i) {
            const QJsonArray layers = savedLayers[i].toArray();
            QStringList presetNames, fontNames;
            for (const QJsonValue &value : layers) {
                const QJsonObject item = value.toObject();
                const QString fontName = item["soundFont"].toString();
                const int fontIndex = m_soundFonts.indexOf(fontName);
                if (fontIndex < 0 || fontIndex >= m_soundFontIds.size())
                    continue;
                const int synthChannel = allocateSynthChannel();
                if (synthChannel < 16)
                    break;
                const int fontId = m_soundFontIds.at(fontIndex);
                const int bank = item["bank"].toInt();
                const int program = item["program"].toInt();
                if (fluid_synth_program_select(m_synth, synthChannel, fontId, bank, program) != FLUID_OK)
                    continue;
                InstrumentLayer layer;
                layer.synthChannel = synthChannel;
                layer.soundFontId = fontId;
                layer.bank = bank;
                layer.program = program;
                layer.soundFontName = fontName;
                fluid_sfont_t *sf = fluid_synth_get_sfont_by_id(m_synth, fontId);
                if (sf) {
                    fluid_preset_t *pr = fluid_sfont_get_preset(sf, bank, program);
                    if (pr) layer.presetName = QString::fromUtf8(fluid_preset_get_name(pr));
                }
                if (layer.presetName.isEmpty()) layer.presetName = QString("Programa %1").arg(program);
                m_channelLayers[i].append(layer);
                presetNames.append(layer.presetName);
                if (!fontNames.contains(fontName)) fontNames.append(fontName);
            }
            m_channelPresetNames[i] = presetNames.join(" + ");
            m_channelSoundFontNames[i] = fontNames.join(" + ");
        }
    }

    for (int i = 0; i < 16; ++i) {
        if (i < volumes.size())
            m_volumes[i] = std::clamp(volumes[i].toDouble(0.8), 0.0, 1.0);
        if (i < pans.size())
            m_pans[i] = std::clamp(pans[i].toDouble(0.5), 0.0, 1.0);
        if (i < mutes.size())
            m_mutes[i] = mutes[i].toBool();
        if (i < solos.size())
            m_solos[i] = solos[i].toBool();
        if (i < programs.size())
            m_programs[i] = programs[i].toInt();
    }

    bool soloAlreadyAssigned = false;
    for (int i = 0; i < 16; ++i) {
        if (m_solos[i]) {
            if (soloAlreadyAssigned) m_solos[i] = false;
            else soloAlreadyAssigned = true;
        }
    }
    for (int i = 0; i < 16; ++i) {
        setChannelVolume(i, m_volumes[i]);
        setChannelPan(i, m_pans[i]);
    }
    emit channelsChanged();
}

bool StudioController::loadScene(const QString &name)
{
    QFile file(scenesDirectory() + "/" + QFileInfo(name).completeBaseName() + ".json");
    if (!file.open(QIODevice::ReadOnly)) {
        setStatus("Cena não encontrada");
        return false;
    }

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);

    if (error.error != QJsonParseError::NoError || !document.isObject()) {
        setStatus("Cena inválida");
        return false;
    }

    applyScene(document.object());
    setStatus("Cena carregada: " + name);
    return true;
}

void StudioController::deleteScene(const QString &name)
{
    QFile::remove(scenesDirectory() + "/" + QFileInfo(name).completeBaseName() + ".json");
    emit scenesChanged();
    setStatus("Cena removida: " + name);
}

