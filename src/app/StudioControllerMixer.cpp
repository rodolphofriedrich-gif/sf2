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

void StudioController::resetLayerEnvelope(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    layer.ampAttackScale = 1.0;
    layer.ampDecayScale = 1.0;
    layer.ampSustainDb = 0.0;
    layer.ampReleaseScale = 1.0;
    applyLayerSynthesis(layer);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Envelope restaurado aos valores padrão"));
}

void StudioController::resetLayerFilter(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    layer.filterAttackScale = 1.0;
    layer.filterDecayScale = 1.0;
    layer.filterSustainPercent = 100.0;
    layer.filterReleaseScale = 1.0;
    layer.filterCutoffHz = 20000.0;
    layer.filterResonanceCb = 0.0;
    layer.filterEnvAmountCents = 0.0;
    applyLayerSynthesis(layer);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Filtro restaurado aos valores padrão"));
}

void StudioController::resetLayerLfo(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    layer.vibratoRateScale = 1.0;
    layer.vibratoDepthCents = 0.0;
    applyLayerSynthesis(layer);
    scheduleTracksChanged();
    setStatus(QStringLiteral("LFO restaurado aos valores padrão"));
}

void StudioController::resetLayerParameters(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    layer.volume = 1.0;
    layer.pan = 0.5;
    layer.muted = false;
    layer.solo = false;
    layer.lowKey = 0;
    layer.highKey = 127;
    layer.reverbSend = ReverbTrimNeutral;
    layer.chorusSend = 0;
    layer.ampAttackScale = 1.0;
    layer.ampDecayScale = 1.0;
    layer.ampSustainDb = 0.0;
    layer.ampReleaseScale = 1.0;
    layer.filterAttackScale = 1.0;
    layer.filterDecayScale = 1.0;
    layer.filterSustainPercent = 100.0;
    layer.filterReleaseScale = 1.0;
    layer.filterCutoffHz = 20000.0;
    layer.filterResonanceCb = 0.0;
    layer.filterEnvAmountCents = 0.0;
    layer.vibratoRateScale = 1.0;
    layer.vibratoDepthCents = 0.0;
    layer.transposeSemitones = 0.0;
    layer.fineTuneCents = 0.0;
    applyLayerSynthesis(layer);
    applyTrackMix(trackIndex);
    setStatus(QStringLiteral("Configurações da camada restauradas aos valores padrão"));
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
