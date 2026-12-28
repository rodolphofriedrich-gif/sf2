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

namespace { constexpr int ReverbTrimNeutral = 64; }

bool StudioController::validTrackIndex(int trackIndex) const
{
    return trackIndex >= 0 && trackIndex < m_tracks.size();
}

bool StudioController::validLayerIndex(int trackIndex, int layerIndex) const
{
    return validTrackIndex(trackIndex) &&
           layerIndex >= 0 && layerIndex < m_tracks.at(trackIndex).layers.size();
}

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

bool StudioController::trackReceivesMidi(const Track &track, int midiChannel) const
{
    return midiChannel >= 0 && midiChannel <= 15 &&
           (track.midiChannel == -1 || track.midiChannel == midiChannel);
}

bool StudioController::trackIsAudible(int trackIndex) const
{
    if (!validTrackIndex(trackIndex))
        return false;
    const Track &track = m_tracks.at(trackIndex);
    if (track.muted)
        return false;
    const bool anyTrackSolo = std::any_of(
        m_tracks.cbegin(), m_tracks.cend(),
        [](const Track &item) { return item.solo; });
    return !anyTrackSolo || track.solo;
}

bool StudioController::layerIsAudible(int trackIndex, int layerIndex) const
{
    if (!validLayerIndex(trackIndex, layerIndex) || !trackIsAudible(trackIndex))
        return false;
    const Track &track = m_tracks.at(trackIndex);
    const InstrumentLayer &layer = track.layers.at(layerIndex);
    if (layer.muted)
        return false;
    const bool anyLayerSolo = std::any_of(
        track.layers.cbegin(), track.layers.cend(),
        [](const InstrumentLayer &item) { return item.solo; });
    return !anyLayerSolo || layer.solo;
}

void StudioController::applyTrackMix(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;

    // Notifica também com o motor desligado: os controles de faixa continuam editáveis.
    scheduleTracksChanged();
    if (!m_synth)
        return;

    Track &track = m_tracks[trackIndex];
    for (int layerIndex = 0; layerIndex < track.layers.size(); ++layerIndex) {
        const InstrumentLayer &layer = track.layers.at(layerIndex);
        const double gain = layerIsAudible(trackIndex, layerIndex)
                                ? std::clamp(track.volume * layer.volume, 0.0, 1.0)
                                : 0.0;
        const int midiVolume = static_cast<int>(std::lround(gain * 127.0));
        const double combinedPan = std::clamp(track.pan + (layer.pan - 0.5), 0.0, 1.0);
        const int midiPan = static_cast<int>(std::lround(combinedPan * 127.0));
        const int reverb = std::clamp(track.reverbSend + (layer.reverbSend - ReverbTrimNeutral), 0, 127);
        const int chorus = std::clamp(track.chorusSend + layer.chorusSend, 0, 127);

        fluid_synth_cc(m_synth, layer.synthChannel, 7, midiVolume);
        fluid_synth_cc(m_synth, layer.synthChannel, 10, midiPan);
        fluid_synth_cc(m_synth, layer.synthChannel, 91, reverb);
        fluid_synth_cc(m_synth, layer.synthChannel, 93, chorus);
        applyLayerSynthesis(layer);
    }
}

void StudioController::applyLayerSynthesis(const InstrumentLayer &layer)
{
    if (!m_synth || layer.synthChannel < 0)
        return;

    const auto timecentsForScale = [](double scale) {
        return static_cast<float>(1200.0 * std::log2(std::clamp(scale, 0.125, 8.0)));
    };
    const auto setGenerator = [this, &layer](int generator, double offset) {
        if (fluid_synth_set_gen(m_synth, layer.synthChannel, generator,
                                static_cast<float>(offset)) != FLUID_OK) {
            qCWarning(lcStudioSynth) << "Falha ao aplicar gerador SF2"
                                     << generator << "na camada" << layer.synthChannel;
        }
    };

    // Tempo do envelope: escala multiplicativa em relação ao envelope nativo do SoundFont.
    setGenerator(GEN_VOLENVATTACK, timecentsForScale(layer.ampAttackScale));
    setGenerator(GEN_VOLENVDECAY, timecentsForScale(layer.ampDecayScale));
    setGenerator(GEN_VOLENVSUSTAIN, std::clamp(layer.ampSustainDb, 0.0, 48.0) * 10.0);
    setGenerator(GEN_VOLENVRELEASE, timecentsForScale(layer.ampReleaseScale));

    // Envelope de modulação aplicado ao envelope do filtro SoundFont.
    setGenerator(GEN_MODENVATTACK, timecentsForScale(layer.filterAttackScale));
    setGenerator(GEN_MODENVDECAY, timecentsForScale(layer.filterDecayScale));
    setGenerator(GEN_MODENVSUSTAIN,
                 (100.0 - std::clamp(layer.filterSustainPercent, 0.0, 100.0)) * 10.0);
    setGenerator(GEN_MODENVRELEASE, timecentsForScale(layer.filterReleaseScale));

    // Filtro low-pass SF2. 20 kHz é a referência aproximada de abertura máxima.
    const double cutoffOffset = std::clamp(1200.0 * std::log2(
        std::clamp(layer.filterCutoffHz, 20.0, 20000.0) / 20000.0), -12000.0, 0.0);
    setGenerator(GEN_FILTERFC, cutoffOffset);
    setGenerator(GEN_FILTERQ, std::clamp(layer.filterResonanceCb, 0.0, 960.0));
    setGenerator(GEN_MODENVTOFILTERFC,
                 std::clamp(layer.filterEnvAmountCents, -12000.0, 12000.0));

    // Vibrato via LFO de modulação do SoundFont.
    setGenerator(GEN_VIBLFOFREQ, timecentsForScale(layer.vibratoRateScale));
    setGenerator(GEN_VIBLFOTOPITCH, std::clamp(layer.vibratoDepthCents, 0.0, 1200.0));
    setGenerator(GEN_COARSETUNE, std::clamp(layer.transposeSemitones, -24.0, 24.0));
    setGenerator(GEN_FINETUNE, std::clamp(layer.fineTuneCents, -100.0, 100.0));
}

void StudioController::applyAllTrackMix()
{
    for (int i = 0; i < m_tracks.size(); ++i)
        applyTrackMix(i);
    scheduleTracksChanged();
}

void StudioController::silenceTrack(int trackIndex)
{
    if (!m_synth || !validTrackIndex(trackIndex))
        return;
    for (const auto &layer : m_tracks.at(trackIndex).layers)
        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
}

QVariantList StudioController::tracks() const
{
    QVariantList result;
    result.reserve(m_tracks.size());

    for (const Track &track : m_tracks) {
        QVariantMap item;
        item.insert(QStringLiteral("id"), track.id);
        item.insert(QStringLiteral("name"), track.name);
        item.insert(QStringLiteral("midiChannel"), track.midiChannel);
        item.insert(QStringLiteral("volume"), track.volume);
        item.insert(QStringLiteral("pan"), track.pan);
        item.insert(QStringLiteral("muted"), track.muted);
        item.insert(QStringLiteral("solo"), track.solo);
        item.insert(QStringLiteral("reverbSend"), track.reverbSend);
        item.insert(QStringLiteral("chorusSend"), track.chorusSend);
        item.insert(QStringLiteral("layerCount"), track.layers.size());

        QVariantList layers;
        for (const InstrumentLayer &layer : track.layers) {
            QVariantMap layerItem;
            layerItem.insert(QStringLiteral("soundFont"), layer.soundFontName);
            layerItem.insert(QStringLiteral("soundFontPath"), layer.soundFontPath);
            layerItem.insert(QStringLiteral("preset"), layer.presetName);
            layerItem.insert(QStringLiteral("bank"), layer.bank);
            layerItem.insert(QStringLiteral("program"), layer.program);
            layerItem.insert(QStringLiteral("volume"), layer.volume);
            layerItem.insert(QStringLiteral("pan"), layer.pan);
            layerItem.insert(QStringLiteral("muted"), layer.muted);
            layerItem.insert(QStringLiteral("solo"), layer.solo);
            layerItem.insert(QStringLiteral("lowKey"), layer.lowKey);
            layerItem.insert(QStringLiteral("highKey"), layer.highKey);
            layerItem.insert(QStringLiteral("reverbSend"), layer.reverbSend);
            layerItem.insert(QStringLiteral("chorusSend"), layer.chorusSend);
            layerItem.insert(QStringLiteral("ampAttackScale"), layer.ampAttackScale);
            layerItem.insert(QStringLiteral("ampDecayScale"), layer.ampDecayScale);
            layerItem.insert(QStringLiteral("ampSustainDb"), layer.ampSustainDb);
            layerItem.insert(QStringLiteral("ampReleaseScale"), layer.ampReleaseScale);
            layerItem.insert(QStringLiteral("filterAttackScale"), layer.filterAttackScale);
            layerItem.insert(QStringLiteral("filterDecayScale"), layer.filterDecayScale);
            layerItem.insert(QStringLiteral("filterSustainPercent"), layer.filterSustainPercent);
            layerItem.insert(QStringLiteral("filterReleaseScale"), layer.filterReleaseScale);
            layerItem.insert(QStringLiteral("filterCutoffHz"), layer.filterCutoffHz);
            layerItem.insert(QStringLiteral("filterResonanceCb"), layer.filterResonanceCb);
            layerItem.insert(QStringLiteral("filterEnvAmountCents"), layer.filterEnvAmountCents);
            layerItem.insert(QStringLiteral("vibratoRateScale"), layer.vibratoRateScale);
            layerItem.insert(QStringLiteral("vibratoDepthCents"), layer.vibratoDepthCents);
            layerItem.insert(QStringLiteral("transposeSemitones"), layer.transposeSemitones);
            layerItem.insert(QStringLiteral("fineTuneCents"), layer.fineTuneCents);
            layers.append(layerItem);
        }
        item.insert(QStringLiteral("layers"), layers);
        result.append(item);
    }
    return result;
}

int StudioController::allocateSynthChannel() const
{
    if (!m_synth)
        return -1;

    for (int candidate = 16; candidate < 256; ++candidate) {
        bool used = false;
        for (const Track &track : m_tracks) {
            for (const InstrumentLayer &layer : track.layers) {
                if (layer.synthChannel == candidate) {
                    used = true;
                    break;
                }
            }
            if (used)
                break;
        }
        if (!used)
            return candidate;
    }
    return -1;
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

void StudioController::setTrackVolume(int trackIndex, double value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].volume = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackPan(int trackIndex, double value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].pan = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackMute(int trackIndex, bool muted)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].muted = muted;
    if (muted)
        silenceTrack(trackIndex);
    applyAllTrackMix();
}

void StudioController::setTrackSolo(int trackIndex, bool solo)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (solo) {
        for (int i = 0; i < m_tracks.size(); ++i) {
            m_tracks[i].solo = (i == trackIndex);
        }
    } else {
        m_tracks[trackIndex].solo = false;
    }
    applyAllTrackMix();
}

void StudioController::setTrackReverbSend(int trackIndex, int value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].reverbSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackChorusSend(int trackIndex, int value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].chorusSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::panicTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex) || !m_synth)
        return;
    silenceTrack(trackIndex);
    setStatus(QStringLiteral("Pânico executado em %1").arg(m_tracks.at(trackIndex).name));
}

void StudioController::resetMixer()
{
    for (Track &track : m_tracks) {
        track.volume = 1.0;
        track.pan = 0.5;
        track.muted = false;
        track.solo = false;
        track.reverbSend = 40;
        track.chorusSend = 0;
        for (InstrumentLayer &layer : track.layers) {
            layer.volume = 1.0;
            layer.pan = 0.5;
            layer.muted = false;
            layer.solo = false;
            layer.reverbSend = ReverbTrimNeutral;
            layer.chorusSend = 0;
        }
    }
    applyAllTrackMix();
    setStatus(QStringLiteral("Mixer restaurado aos valores padrão"));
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

void StudioController::setLayerVolume(int trackIndex, int layerIndex, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].volume = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerPan(int trackIndex, int layerIndex, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].pan = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerMute(int trackIndex, int layerIndex, bool muted)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].muted = muted;
    if (muted && m_synth)
        fluid_synth_all_sounds_off(m_synth, m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerSolo(int trackIndex, int layerIndex, bool solo)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    Track &track = m_tracks[trackIndex];
    if (solo) {
        for (int i = 0; i < track.layers.size(); ++i) {
            track.layers[i].solo = (i == layerIndex);
        }
    } else {
        track.layers[layerIndex].solo = false;
    }
    applyTrackMix(trackIndex);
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

void StudioController::setLayerReverbSend(int trackIndex, int layerIndex, int value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].reverbSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerChorusSend(int trackIndex, int layerIndex, int value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].chorusSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerSynthesisParameter(int trackIndex, int layerIndex,
                                                       const QString &parameter, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex) || !std::isfinite(value))
        return;

    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    if (parameter == QStringLiteral("ampAttackScale"))
        layer.ampAttackScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("ampDecayScale"))
        layer.ampDecayScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("ampSustainDb"))
        layer.ampSustainDb = std::clamp(value, 0.0, 48.0);
    else if (parameter == QStringLiteral("ampReleaseScale"))
        layer.ampReleaseScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterAttackScale"))
        layer.filterAttackScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterDecayScale"))
        layer.filterDecayScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterSustainPercent"))
        layer.filterSustainPercent = std::clamp(value, 0.0, 100.0);
    else if (parameter == QStringLiteral("filterReleaseScale"))
        layer.filterReleaseScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterCutoffHz"))
        layer.filterCutoffHz = std::clamp(value, 20.0, 20000.0);
    else if (parameter == QStringLiteral("filterResonanceCb"))
        layer.filterResonanceCb = std::clamp(value, 0.0, 960.0);
    else if (parameter == QStringLiteral("filterEnvAmountCents"))
        layer.filterEnvAmountCents = std::clamp(value, -12000.0, 12000.0);
    else if (parameter == QStringLiteral("vibratoRateScale"))
        layer.vibratoRateScale = std::clamp(value, 0.1, 10.0);
    else if (parameter == QStringLiteral("vibratoDepthCents"))
        layer.vibratoDepthCents = std::clamp(value, 0.0, 1200.0);
    else if (parameter == QStringLiteral("transposeSemitones"))
        layer.transposeSemitones = std::clamp(value, -24.0, 24.0);
    else if (parameter == QStringLiteral("fineTuneCents"))
        layer.fineTuneCents = std::clamp(value, -100.0, 100.0);
    else
        return;

    applyLayerSynthesis(layer);
    scheduleTracksChanged();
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
