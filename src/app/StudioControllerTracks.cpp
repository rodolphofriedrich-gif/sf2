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

QString StudioController::uniqueTrackName(const QString &baseName, int ignoreTrackIndex) const
{
    const QString cleanBase = baseName.trimmed().left(32);
    auto isTaken = [this, ignoreTrackIndex](const QString &candidate) {
        for (int i = 0; i < m_tracks.size(); ++i) {
            if (i == ignoreTrackIndex)
                continue;
            if (m_tracks.at(i).name.compare(candidate, Qt::CaseInsensitive) == 0)
                return true;
        }
        return false;
    };

    if (!isTaken(cleanBase))
        return cleanBase;

    for (int suffix = 2; suffix < 100000; ++suffix) {
        const QString ending = QStringLiteral(" %1").arg(suffix);
        const QString candidate = cleanBase.left(std::max(1, 32 - static_cast<int>(ending.size()))) + ending;
        if (!isTaken(candidate))
            return candidate;
    }
    return QStringLiteral("Faixa %1").arg(m_nextTrackId);
}

int StudioController::addTrack()
{
    if (m_tracks.size() >= MaximumTrackCount) {
        setStatus(QStringLiteral("Limite de %1 faixas atingido").arg(MaximumTrackCount));
        return -1;
    }

    Track track;
    track.id = m_nextTrackId++;
    track.name = uniqueTrackName(QStringLiteral("Faixa %1").arg(m_tracks.size() + 1));
    track.midiChannel = m_tracks.size() % 16;
    m_tracks.append(track);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Nova faixa criada: %1").arg(track.name));
    return m_tracks.size() - 1;
}

void StudioController::removeTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (m_tracks.size() <= 1) {
        setStatus(QStringLiteral("O mixer precisa manter ao menos uma faixa"));
        return;
    }

    silenceTrack(trackIndex);
    const QString removedName = m_tracks.at(trackIndex).name;
    m_tracks.removeAt(trackIndex);
    applyAllTrackMix();
    setStatus(QStringLiteral("Faixa removida: %1").arg(removedName));
}

void StudioController::duplicateTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (m_tracks.size() >= MaximumTrackCount) {
        setStatus(QStringLiteral("Limite de %1 faixas atingido").arg(MaximumTrackCount));
        return;
    }

    const Track source = m_tracks.at(trackIndex);
    Track copy = source;
    copy.id = m_nextTrackId++;
    copy.name = uniqueTrackName(source.name.left(23) + QStringLiteral(" (cópia)"));
    copy.solo = false; // Solo é exclusivo entre faixas; a cópia não herda o solo global.
    copy.layers.clear();
    m_tracks.append(copy);
    const int destinationIndex = m_tracks.size() - 1;

    for (const InstrumentLayer &sourceLayer : source.layers) {
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0 ||
            fluid_synth_program_select(m_synth, synthChannel,
                                       sourceLayer.soundFontId,
                                       sourceLayer.bank, sourceLayer.program) != FLUID_OK) {
            silenceTrack(destinationIndex);
            m_tracks.removeAt(destinationIndex);
            setStatus(QStringLiteral("Não foi possível duplicar: limite de camadas ou preset indisponível"));
            return;
        }
        InstrumentLayer layer = sourceLayer;
        layer.synthChannel = synthChannel;
        m_tracks[destinationIndex].layers.append(layer);
    }

    applyTrackMix(destinationIndex);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Faixa duplicada: %1").arg(m_tracks.at(destinationIndex).name));
}

void StudioController::setTrackName(int trackIndex, const QString &name)
{
    if (!validTrackIndex(trackIndex))
        return;
    const QString cleanName = name.trimmed();
    if (cleanName.isEmpty() || cleanName.size() > 32) {
        reportError(QStringLiteral("Nome de faixa inválido"),
                    QStringLiteral("Use entre 1 e 32 caracteres."));
        return;
    }
    for (int i = 0; i < m_tracks.size(); ++i) {
        if (i != trackIndex && m_tracks.at(i).name.compare(cleanName, Qt::CaseInsensitive) == 0) {
            reportError(QStringLiteral("Nome de faixa em uso"),
                        QStringLiteral("Já existe outra faixa com esse nome."));
            return;
        }
    }
    m_tracks[trackIndex].name = uniqueTrackName(cleanName, trackIndex);
    scheduleTracksChanged();
}

void StudioController::setTrackMidiChannel(int trackIndex, int midiChannel)
{
    if (!validTrackIndex(trackIndex) || midiChannel < -1 || midiChannel > 15)
        return;
    Track &track = m_tracks[trackIndex];
    if (track.midiChannel == midiChannel)
        return;
    silenceTrack(trackIndex);
    track.midiChannel = midiChannel;
    scheduleTracksChanged();
    setStatus(midiChannel < 0
                  ? QStringLiteral("%1 recebe todos os canais MIDI").arg(track.name)
                  : QString("%1 recebe MIDI %2").arg(track.name).arg(midiChannel + 1));
}

void StudioController::selectPreset(int trackIndex, int presetIndex)
{
    selectPreset(trackIndex, m_activeSoundFont, presetIndex);
}

void StudioController::selectPreset(int trackIndex, const QString &soundFontName, int presetIndex)
{
    if (!m_synth || !validTrackIndex(trackIndex) || soundFontName.isEmpty()) {
        setStatus("Selecione um SoundFont e uma faixa válidos");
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

        if (m_tracks.at(trackIndex).layers.size() >= MaximumSynthLayers) {
            setStatus(QStringLiteral("Limite de instrumentos por faixa atingido"));
            return;
        }
        const int bank = fluid_preset_get_banknum(preset);
        const int program = fluid_preset_get_num(preset);
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0) {
            setStatus(QStringLiteral("Limite de %1 instrumentos no motor atingido").arg(MaximumSynthLayers));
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
        layer.soundFontPath = m_soundFontPaths.value(soundFontIndex);
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
        m_tracks[trackIndex].layers.append(layer);
        applyTrackMix(trackIndex);
        setStatus(QString("%1 instrumento(s) em %2")
                      .arg(m_tracks.at(trackIndex).layers.size())
                      .arg(m_tracks.at(trackIndex).name));
        return;
    }

    setStatus("Preset não encontrado no SoundFont selecionado");
}

void StudioController::replaceLayerPreset(int trackIndex, int layerIndex,
                                              const QString &soundFontName, int presetIndex)
{
    if (!m_synth || !validLayerIndex(trackIndex, layerIndex) || soundFontName.isEmpty()) {
        setStatus(QStringLiteral("Selecione uma camada, SoundFont e preset válidos"));
        return;
    }

    const int soundFontIndex = m_soundFonts.indexOf(soundFontName);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size()) {
        setStatus(QStringLiteral("SoundFont selecionado não está carregado"));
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
        InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];

        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
        if (fluid_synth_program_select(m_synth, layer.synthChannel,
                                       soundFontId, bank, program) != FLUID_OK) {
            setStatus(QStringLiteral("O FluidSynth não conseguiu substituir o preset"));
            return;
        }

        layer.soundFontId = soundFontId;
        layer.bank = bank;
        layer.program = program;
        layer.soundFontName = soundFontName;
        layer.soundFontPath = m_soundFontPaths.value(soundFontIndex);
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));

        applyTrackMix(trackIndex);
        setStatus(QStringLiteral("Preset substituído: %1").arg(layer.presetName));
        return;
    }

    setStatus(QStringLiteral("Preset não encontrado no SoundFont selecionado"));
}

void StudioController::removeLayer(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    if (m_synth)
        fluid_synth_all_sounds_off(m_synth, m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel);

    const QString presetName = m_tracks.at(trackIndex).layers.at(layerIndex).presetName;
    m_tracks[trackIndex].layers.removeAt(layerIndex);
    applyTrackMix(trackIndex);
    setStatus(QStringLiteral("Instrumento removido: %1").arg(presetName));
}

void StudioController::setLayerKeyRange(int trackIndex, int layerIndex, int lowKey, int highKey)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    if (lowKey < 0 || highKey > 127 || lowKey > highKey) {
        reportError(QStringLiteral("Zona de teclado inválida"),
                    QStringLiteral("A nota inicial deve ser menor ou igual à nota final, entre 0 e 127."));
        return;
    }

    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    if (layer.lowKey == lowKey && layer.highKey == highKey)
        return;
    if (m_synth)
        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
    layer.lowKey = lowKey;
    layer.highKey = highKey;
    scheduleTracksChanged();
    setStatus(QString("Zona da camada atualizada: %1–%2").arg(lowKey).arg(highKey));
}

void StudioController::testLayer(int trackIndex, int layerIndex)
{
    if (!m_synth || !validLayerIndex(trackIndex, layerIndex))
        return;
    const int synthChannel = m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel;
    fluid_synth_noteon(m_synth, synthChannel, 60, 92);
    QTimer::singleShot(420, this, [this, synthChannel]() {
        if (m_synth)
            fluid_synth_noteoff(m_synth, synthChannel, 60);
    });
}
