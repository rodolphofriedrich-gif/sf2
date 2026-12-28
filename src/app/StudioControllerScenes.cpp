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


Q_DECLARE_LOGGING_CATEGORY(lcStudioScenes)

bool StudioController::isValidSceneName(const QString &name)
{
    static const QRegularExpression safeName(QStringLiteral("^[A-Za-z0-9 _-]{1,64}$"));
    return name == name.trimmed() && safeName.match(name).hasMatch();
}

QString StudioController::scenesDirectory() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/scenes";
}

QStringList StudioController::scenes() const
{
    QDir directory(scenesDirectory());
    QStringList result;
    for (const QString &file : directory.entryList({"*.json"}, QDir::Files)) {
        const QString name = QFileInfo(file).completeBaseName();
        if (isValidSceneName(name))
            result << name;
    }
    return result;
}

QJsonObject StudioController::captureScene() const
{
    QJsonObject scene;
    scene.insert(QStringLiteral("version"), 5);
    scene.insert(QStringLiteral("audioFx"), QJsonObject::fromVariantMap(m_audioFx.parameters()));
    scene.insert(QStringLiteral("soundFont"), m_activeSoundFont);
    scene.insert(QStringLiteral("reverb"), m_reverb);
    scene.insert(QStringLiteral("chorus"), m_chorus);
    scene.insert(QStringLiteral("masterVolume"), m_masterVolume);
    scene.insert(QStringLiteral("reverbRoomSize"), m_reverbRoomSize);
    scene.insert(QStringLiteral("reverbDamping"), m_reverbDamping);
    scene.insert(QStringLiteral("reverbWidth"), m_reverbWidth);
    scene.insert(QStringLiteral("reverbLevel"), m_reverbLevel);
    scene.insert(QStringLiteral("chorusVoices"), m_chorusVoices);
    scene.insert(QStringLiteral("chorusLevel"), m_chorusLevel);
    scene.insert(QStringLiteral("chorusSpeed"), m_chorusSpeed);
    scene.insert(QStringLiteral("chorusDepth"), m_chorusDepth);
    scene.insert(QStringLiteral("chorusType"), m_chorusType);

    QJsonArray tracks;
    for (const Track &track : m_tracks) {
        QJsonObject trackObject;
        trackObject.insert(QStringLiteral("id"), track.id);
        trackObject.insert(QStringLiteral("name"), track.name);
        trackObject.insert(QStringLiteral("midiChannel"), track.midiChannel);
        trackObject.insert(QStringLiteral("volume"), track.volume);
        trackObject.insert(QStringLiteral("pan"), track.pan);
        trackObject.insert(QStringLiteral("muted"), track.muted);
        trackObject.insert(QStringLiteral("solo"), track.solo);
        trackObject.insert(QStringLiteral("reverbSend"), track.reverbSend);
        trackObject.insert(QStringLiteral("chorusSend"), track.chorusSend);

        QJsonArray layers;
        for (const InstrumentLayer &layer : track.layers) {
            QJsonObject layerObject;
            layerObject.insert(QStringLiteral("soundFont"), layer.soundFontName);
            layerObject.insert(QStringLiteral("soundFontPath"), layer.soundFontPath);
            layerObject.insert(QStringLiteral("bank"), layer.bank);
            layerObject.insert(QStringLiteral("program"), layer.program);
            layerObject.insert(QStringLiteral("volume"), layer.volume);
            layerObject.insert(QStringLiteral("pan"), layer.pan);
            layerObject.insert(QStringLiteral("muted"), layer.muted);
            layerObject.insert(QStringLiteral("solo"), layer.solo);
            layerObject.insert(QStringLiteral("lowKey"), layer.lowKey);
            layerObject.insert(QStringLiteral("highKey"), layer.highKey);
            layerObject.insert(QStringLiteral("reverbSend"), layer.reverbSend);
            layerObject.insert(QStringLiteral("chorusSend"), layer.chorusSend);
            layerObject.insert(QStringLiteral("ampAttackScale"), layer.ampAttackScale);
            layerObject.insert(QStringLiteral("ampDecayScale"), layer.ampDecayScale);
            layerObject.insert(QStringLiteral("ampSustainDb"), layer.ampSustainDb);
            layerObject.insert(QStringLiteral("ampReleaseScale"), layer.ampReleaseScale);
            layerObject.insert(QStringLiteral("filterAttackScale"), layer.filterAttackScale);
            layerObject.insert(QStringLiteral("filterDecayScale"), layer.filterDecayScale);
            layerObject.insert(QStringLiteral("filterSustainPercent"), layer.filterSustainPercent);
            layerObject.insert(QStringLiteral("filterReleaseScale"), layer.filterReleaseScale);
            layerObject.insert(QStringLiteral("filterCutoffHz"), layer.filterCutoffHz);
            layerObject.insert(QStringLiteral("filterResonanceCb"), layer.filterResonanceCb);
            layerObject.insert(QStringLiteral("filterEnvAmountCents"), layer.filterEnvAmountCents);
            layerObject.insert(QStringLiteral("vibratoRateScale"), layer.vibratoRateScale);
            layerObject.insert(QStringLiteral("vibratoDepthCents"), layer.vibratoDepthCents);
            layerObject.insert(QStringLiteral("transposeSemitones"), layer.transposeSemitones);
            layerObject.insert(QStringLiteral("fineTuneCents"), layer.fineTuneCents);
            layers.append(layerObject);
        }
        trackObject.insert(QStringLiteral("layers"), layers);
        tracks.append(trackObject);
    }
    scene.insert(QStringLiteral("tracks"), tracks);
    return scene;
}

bool StudioController::validateSceneObject(const QJsonObject &scene, QString *errorMessage)
{
    auto fail = [errorMessage](const QString &message) {
        if (errorMessage)
            *errorMessage = message;
        return false;
    };

    const QJsonValue versionValue = scene.value(QStringLiteral("version"));
    const int version = versionValue.isUndefined() ? 0 : versionValue.toInt(-1);
    if (version < 0 || version > 5)
        return fail(QStringLiteral("Versão de cena não suportada."));

    const QJsonValue masterVolume = scene.value(QStringLiteral("masterVolume"));
    const QJsonValue reverb = scene.value(QStringLiteral("reverb"));
    const QJsonValue chorus = scene.value(QStringLiteral("chorus"));
    const QJsonValue activeSoundFont = scene.value(QStringLiteral("soundFont"));
    if ((!masterVolume.isUndefined() &&
         (!masterVolume.isDouble() || masterVolume.toDouble() < 0.0 || masterVolume.toDouble() > 1.0)) ||
        (!reverb.isUndefined() && !reverb.isBool()) ||
        (!chorus.isUndefined() && !chorus.isBool()) ||
        (!activeSoundFont.isUndefined() && !activeSoundFont.isString()))
        return fail(QStringLiteral("Metadados principais da cena inválidos."));

    auto isIntegerInRange = [](const QJsonValue &value, int minimum, int maximum) {
        return value.isDouble() && std::floor(value.toDouble()) == value.toDouble() &&
               value.toDouble() >= minimum && value.toDouble() <= maximum;
    };
    auto isRealInRange = [](const QJsonValue &value, double minimum, double maximum) {
        return value.isDouble() && value.toDouble() >= minimum && value.toDouble() <= maximum;
    };
    auto isBoolOrMissing = [](const QJsonValue &value) {
        return value.isUndefined() || value.isBool();
    };
    auto isIntOrMissing = [&isIntegerInRange](const QJsonValue &value, int minimum, int maximum) {
        return value.isUndefined() || isIntegerInRange(value, minimum, maximum);
    };
    auto isRealOrMissing = [&isRealInRange](const QJsonValue &value, double minimum, double maximum) {
        return value.isUndefined() || isRealInRange(value, minimum, maximum);
    };

    if (!isRealOrMissing(scene.value(QStringLiteral("reverbRoomSize")), 0.0, 1.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbDamping")), 0.0, 1.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbWidth")), 0.0, 100.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbLevel")), 0.0, 1.0) ||
        !isIntOrMissing(scene.value(QStringLiteral("chorusVoices")), 0, 99) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusLevel")), 0.0, 10.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusSpeed")), 0.1, 5.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusDepth")), 0.0, 21.0) ||
        !isIntOrMissing(scene.value(QStringLiteral("chorusType")), 0, 1))
        return fail(QStringLiteral("Parâmetros globais de efeitos inválidos."));

    const QJsonValue audioFxValue = scene.value(QStringLiteral("audioFx"));
    if (!audioFxValue.isUndefined()) {
        if (!audioFxValue.isObject())
            return fail(QStringLiteral("Configuração de processamento master inválida."));
        const QJsonObject audioFx = audioFxValue.toObject();
        const QSet<QString> booleanKeys = {
            QStringLiteral("eq"), QStringLiteral("filters"), QStringLiteral("gate"),
            QStringLiteral("compressor"), QStringLiteral("drive"), QStringLiteral("delay"),
            QStringLiteral("stereo"), QStringLiteral("limiter")
        };
        const QHash<QString, QPair<double, double>> numericRanges = {
            {QStringLiteral("inputGainDb"), {-24.0, 24.0}},
            {QStringLiteral("outputGainDb"), {-24.0, 12.0}},
            {QStringLiteral("highPassHz"), {20.0, 1000.0}},
            {QStringLiteral("lowPassHz"), {1000.0, 20000.0}},
            {QStringLiteral("lowEqDb"), {-12.0, 12.0}},
            {QStringLiteral("midEqDb"), {-12.0, 12.0}},
            {QStringLiteral("highEqDb"), {-12.0, 12.0}},
            {QStringLiteral("gateThresholdDb"), {-80.0, -12.0}},
            {QStringLiteral("compressorThresholdDb"), {-48.0, 0.0}},
            {QStringLiteral("compressorRatio"), {1.0, 20.0}},
            {QStringLiteral("compressorAttackMs"), {0.1, 100.0}},
            {QStringLiteral("compressorReleaseMs"), {10.0, 1000.0}},
            {QStringLiteral("driveDb"), {0.0, 24.0}},
            {QStringLiteral("delayTimeMs"), {1.0, 1900.0}},
            {QStringLiteral("delayFeedback"), {0.0, 0.92}},
            {QStringLiteral("delayMix"), {0.0, 1.0}},
            {QStringLiteral("stereoWidth"), {0.0, 2.0}},
            {QStringLiteral("limiterCeilingDb"), {-12.0, 0.0}}
        };
        for (auto it = audioFx.constBegin(); it != audioFx.constEnd(); ++it) {
            if (booleanKeys.contains(it.key())) {
                if (!it.value().isBool())
                    return fail(QStringLiteral("Chave liga/desliga de efeito inválida."));
            } else if (numericRanges.contains(it.key())) {
                const auto range = numericRanges.value(it.key());
                if (!it.value().isDouble() || !std::isfinite(it.value().toDouble()) ||
                    it.value().toDouble() < range.first || it.value().toDouble() > range.second)
                    return fail(QStringLiteral("Parâmetro de efeito fora do intervalo permitido."));
            } else {
                return fail(QStringLiteral("A cena contém um parâmetro de áudio desconhecido."));
            }
        }
    }

    if (version >= 3) {
        const QJsonValue tracksValue = scene.value(QStringLiteral("tracks"));
        if (!tracksValue.isArray() || tracksValue.toArray().isEmpty() ||
            tracksValue.toArray().size() > MaximumTrackCount)
            return fail(QStringLiteral("A cena precisa conter entre 1 e 16 faixas."));

        QSet<int> trackIds;
        QSet<QString> trackNames;
        int totalLayers = 0;
        for (const QJsonValue &trackValue : tracksValue.toArray()) {
            if (!trackValue.isObject())
                return fail(QStringLiteral("Estrutura de faixa inválida."));
            const QJsonObject track = trackValue.toObject();
            const QJsonValue id = track.value(QStringLiteral("id"));
            const QJsonValue name = track.value(QStringLiteral("name"));
            const QJsonValue midiChannel = track.value(QStringLiteral("midiChannel"));
            const QString normalizedTrackName = name.toString().trimmed().toCaseFolded();
            if (!isIntegerInRange(id, 0, 1000000) || trackIds.contains(id.toInt()) ||
                !name.isString() || normalizedTrackName.isEmpty() || name.toString().size() > 32 ||
                trackNames.contains(normalizedTrackName) ||
                !isIntegerInRange(midiChannel, -1, 15) ||
                !isRealOrMissing(track.value(QStringLiteral("volume")), 0.0, 1.0) ||
                !isRealOrMissing(track.value(QStringLiteral("pan")), 0.0, 1.0) ||
                !isBoolOrMissing(track.value(QStringLiteral("muted"))) ||
                !isBoolOrMissing(track.value(QStringLiteral("solo"))) ||
                !isIntOrMissing(track.value(QStringLiteral("reverbSend")), 0, 127) ||
                !isIntOrMissing(track.value(QStringLiteral("chorusSend")), 0, 127))
                return fail(QStringLiteral("Dados de faixa inválidos."));
            trackIds.insert(id.toInt());
            trackNames.insert(normalizedTrackName);

            const QJsonValue layersValue = track.value(QStringLiteral("layers"));
            if (!layersValue.isArray())
                return fail(QStringLiteral("Lista de instrumentos inválida."));
            totalLayers += layersValue.toArray().size();
            if (totalLayers > MaximumSynthLayers)
                return fail(QStringLiteral("A cena excede o limite de 240 instrumentos."));

            for (const QJsonValue &layerValue : layersValue.toArray()) {
                if (!layerValue.isObject())
                    return fail(QStringLiteral("Instrumento inválido."));
                const QJsonObject layer = layerValue.toObject();
                const QJsonValue font = layer.value(QStringLiteral("soundFont"));
                const QJsonValue path = layer.value(QStringLiteral("soundFontPath"));
                const QJsonValue bank = layer.value(QStringLiteral("bank"));
                const QJsonValue program = layer.value(QStringLiteral("program"));
                if (!font.isString() ||
                    (!path.isUndefined() && !path.isString()) ||
                    !isIntOrMissing(bank, 0, 16383) ||
                    !isIntOrMissing(program, 0, 127) ||
                    !isRealOrMissing(layer.value(QStringLiteral("volume")), 0.0, 1.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("pan")), 0.0, 1.0) ||
                    !isBoolOrMissing(layer.value(QStringLiteral("muted"))) ||
                    !isBoolOrMissing(layer.value(QStringLiteral("solo"))) ||
                    !isIntOrMissing(layer.value(QStringLiteral("lowKey")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("highKey")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("reverbSend")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("chorusSend")), 0, 127) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampAttackScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampDecayScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampSustainDb")), 0.0, 48.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampReleaseScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterAttackScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterDecayScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterSustainPercent")), 0.0, 100.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterReleaseScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterCutoffHz")), 20.0, 20000.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterResonanceCb")), 0.0, 960.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterEnvAmountCents")), -12000.0, 12000.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("vibratoRateScale")), 0.1, 10.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("vibratoDepthCents")), 0.0, 1200.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("transposeSemitones")), -24.0, 24.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("fineTuneCents")), -100.0, 100.0))
                    return fail(QStringLiteral("Parâmetros de instrumento inválidos."));
                const int low = layer.value(QStringLiteral("lowKey")).toInt(0);
                const int high = layer.value(QStringLiteral("highKey")).toInt(127);
                if (low > high)
                    return fail(QStringLiteral("Zona de teclado inválida."));
            }
        }
        return true;
    }

    auto validateNumericArray = [&scene, &isRealInRange, &isIntegerInRange](const QString &key,
                                                                           double minimum,
                                                                           double maximum,
                                                                           bool integer) {
        const QJsonValue value = scene.value(key);
        if (value.isUndefined())
            return true;
        if (!value.isArray() || value.toArray().size() > 16)
            return false;
        for (const QJsonValue &entry : value.toArray()) {
            if (integer ? !isIntegerInRange(entry, static_cast<int>(minimum), static_cast<int>(maximum))
                        : !isRealInRange(entry, minimum, maximum))
                return false;
        }
        return true;
    };
    auto validateBoolArray = [&scene](const QString &key) {
        const QJsonValue value = scene.value(key);
        if (value.isUndefined())
            return true;
        if (!value.isArray() || value.toArray().size() > 16)
            return false;
        for (const QJsonValue &entry : value.toArray())
            if (!entry.isBool())
                return false;
        return true;
    };

    if (!validateNumericArray(QStringLiteral("volumes"), 0.0, 1.0, false) ||
        !validateNumericArray(QStringLiteral("pans"), 0.0, 1.0, false) ||
        !validateBoolArray(QStringLiteral("mutes")) ||
        !validateBoolArray(QStringLiteral("solos")) ||
        !validateNumericArray(QStringLiteral("programs"), 0.0, 127.0, true) ||
        !validateNumericArray(QStringLiteral("reverbSends"), 0.0, 1.0, false) ||
        !validateNumericArray(QStringLiteral("chorusSends"), 0.0, 1.0, false))
        return fail(QStringLiteral("Arrays de canais inválidos."));

    const QJsonValue channelLayersValue = scene.value(QStringLiteral("channelLayers"));
    if (!channelLayersValue.isUndefined() &&
        (!channelLayersValue.isArray() || channelLayersValue.toArray().size() > 16))
        return fail(QStringLiteral("Lista de canais da cena inválida."));

    int totalLayers = 0;
    for (const QJsonValue &channelValue : channelLayersValue.toArray()) {
        if (!channelValue.isArray())
            return fail(QStringLiteral("Lista de camadas inválida."));
        totalLayers += channelValue.toArray().size();
        if (totalLayers > MaximumSynthLayers)
            return fail(QStringLiteral("A cena excede o limite de 240 instrumentos."));
        for (const QJsonValue &layerValue : channelValue.toArray()) {
            if (!layerValue.isObject())
                return fail(QStringLiteral("Camada de instrumento inválida."));
            const QJsonObject layer = layerValue.toObject();
            const QJsonValue font = layer.value(QStringLiteral("soundFont"));
            const QJsonValue path = layer.value(QStringLiteral("soundFontPath"));
            if ((!font.isUndefined() && !font.isString()) ||
                (!path.isUndefined() && !path.isString()) ||
                !isIntOrMissing(layer.value(QStringLiteral("bank")), 0, 16383) ||
                !isIntOrMissing(layer.value(QStringLiteral("program")), 0, 127) ||
                !isIntOrMissing(layer.value(QStringLiteral("lowKey")), 0, 127) ||
                !isIntOrMissing(layer.value(QStringLiteral("highKey")), 0, 127))
                return fail(QStringLiteral("Dados de camada legada inválidos."));
            if (layer.value(QStringLiteral("lowKey")).toInt(0) >
                layer.value(QStringLiteral("highKey")).toInt(127))
                return fail(QStringLiteral("Zona de teclado legada inválida."));
        }
    }
    return true;
}

void StudioController::applyScene(const QJsonObject &scene)
{
    setEffects(scene.value(QStringLiteral("reverb")).toBool(true),
               scene.value(QStringLiteral("chorus")).toBool(true));
    setMasterVolume(scene.value(QStringLiteral("masterVolume")).toDouble(m_masterVolume));
    // Cenas v0–v3 não armazenavam parâmetros detalhados: restaurar os defaults
    // nativos do FluidSynth 2.4.x, em vez de reaproveitar valores de outra cena.
    setReverbParameters(scene.value(QStringLiteral("reverbRoomSize")).toDouble(0.2),
                        scene.value(QStringLiteral("reverbDamping")).toDouble(0.0),
                        scene.value(QStringLiteral("reverbWidth")).toDouble(100.0),
                        scene.value(QStringLiteral("reverbLevel")).toDouble(0.9));
    setChorusParameters(scene.value(QStringLiteral("chorusVoices")).toInt(3),
                        scene.value(QStringLiteral("chorusLevel")).toDouble(0.6),
                        scene.value(QStringLiteral("chorusSpeed")).toDouble(0.2),
                        scene.value(QStringLiteral("chorusDepth")).toDouble(4.25),
                        scene.value(QStringLiteral("chorusType")).toInt(FLUID_CHORUS_MOD_SINE));

    const QJsonObject audioFx = scene.value(QStringLiteral("audioFx")).toObject();
    if (audioFx.isEmpty()) {
        // Cenas antigas não possuem rack DSP: restaurar os padrões de fábrica.
        m_audioFx.resetParameters();
        emit audioFxChanged();
    } else {
        for (auto it = audioFx.constBegin(); it != audioFx.constEnd(); ++it) {
            if (it.value().isBool())
                setAudioFxEnabled(it.key(), it.value().toBool());
            else if (it.value().isDouble())
                setAudioFxParameter(it.key(), it.value().toDouble());
        }
    }

    const int version = scene.value(QStringLiteral("version")).toInt(0);
    QVector<QJsonObject> trackObjects;

    if (version >= 3) {
        for (const QJsonValue &value : scene.value(QStringLiteral("tracks")).toArray())
            trackObjects.append(value.toObject());
    } else {
        const QJsonArray volumes = scene.value(QStringLiteral("volumes")).toArray();
        const QJsonArray pans = scene.value(QStringLiteral("pans")).toArray();
        const QJsonArray mutes = scene.value(QStringLiteral("mutes")).toArray();
        const QJsonArray solos = scene.value(QStringLiteral("solos")).toArray();
        const QJsonArray reverbSends = scene.value(QStringLiteral("reverbSends")).toArray();
        const QJsonArray chorusSends = scene.value(QStringLiteral("chorusSends")).toArray();
        const QJsonArray channelLayers = scene.value(QStringLiteral("channelLayers")).toArray();

        for (int channel = 0; channel < 16; ++channel) {
            QJsonObject track;
            track.insert(QStringLiteral("id"), channel);
            track.insert(QStringLiteral("name"), QStringLiteral("Faixa %1").arg(channel + 1));
            track.insert(QStringLiteral("midiChannel"), channel);
            track.insert(QStringLiteral("volume"), channel < volumes.size() ? volumes[channel].toDouble(0.8) : 0.8);
            track.insert(QStringLiteral("pan"), channel < pans.size() ? pans[channel].toDouble(0.5) : 0.5);
            track.insert(QStringLiteral("muted"), channel < mutes.size() ? mutes[channel].toBool() : false);
            track.insert(QStringLiteral("solo"), channel < solos.size() ? solos[channel].toBool() : false);
            track.insert(QStringLiteral("reverbSend"),
                          channel < reverbSends.size()
                              ? static_cast<int>(std::lround(reverbSends[channel].toDouble(40.0 / 127.0) * 127.0))
                              : 40);
            track.insert(QStringLiteral("chorusSend"),
                          channel < chorusSends.size()
                              ? static_cast<int>(std::lround(chorusSends[channel].toDouble(0.0) * 127.0))
                              : 0);

            QJsonArray migratedLayers;
            if (channel < channelLayers.size()) {
                for (const QJsonValue &oldLayerValue : channelLayers[channel].toArray()) {
                    QJsonObject oldLayer = oldLayerValue.toObject();
                    oldLayer.insert(QStringLiteral("volume"), 1.0);
                    oldLayer.insert(QStringLiteral("pan"), 0.5);
                    oldLayer.insert(QStringLiteral("muted"), false);
                    oldLayer.insert(QStringLiteral("solo"), false);
                    oldLayer.insert(QStringLiteral("reverbSend"), ReverbTrimNeutral);
                    oldLayer.insert(QStringLiteral("chorusSend"), 0);
                    migratedLayers.append(oldLayer);
                }
            }
            track.insert(QStringLiteral("layers"), migratedLayers);
            trackObjects.append(track);
        }
    }

    for (int i = 0; i < m_tracks.size(); ++i)
        silenceTrack(i);
    m_tracks.clear();
    m_nextTrackId = 0;

    for (const QJsonObject &trackObject : trackObjects) {
        Track track;
        track.id = trackObject.value(QStringLiteral("id")).toInt(m_nextTrackId);
        m_nextTrackId = std::max(m_nextTrackId, track.id + 1);
        track.name = trackObject.value(QStringLiteral("name")).toString(QStringLiteral("Faixa %1").arg(m_tracks.size() + 1));
        track.midiChannel = std::clamp(trackObject.value(QStringLiteral("midiChannel")).toInt(0), -1, 15);
        track.volume = std::clamp(trackObject.value(QStringLiteral("volume")).toDouble(0.8), 0.0, 1.0);
        track.pan = std::clamp(trackObject.value(QStringLiteral("pan")).toDouble(0.5), 0.0, 1.0);
        track.muted = trackObject.value(QStringLiteral("muted")).toBool(false);
        track.solo = trackObject.value(QStringLiteral("solo")).toBool(false);
        track.reverbSend = std::clamp(trackObject.value(QStringLiteral("reverbSend")).toInt(40), 0, 127);
        track.chorusSend = std::clamp(trackObject.value(QStringLiteral("chorusSend")).toInt(0), 0, 127);
        m_tracks.append(track);
        const int trackIndex = m_tracks.size() - 1;

        for (const QJsonValue &layerValue : trackObject.value(QStringLiteral("layers")).toArray()) {
            const QJsonObject layerObject = layerValue.toObject();
            const QString fontName = layerObject.value(QStringLiteral("soundFont")).toString();
            const QString fontPath = layerObject.value(QStringLiteral("soundFontPath")).toString();

            int fontIndex = m_soundFonts.indexOf(fontName);
            if (fontIndex < 0 && !fontPath.isEmpty() && QFile::exists(fontPath)) {
                loadSoundFont(fontPath);
                fontIndex = m_soundFontPaths.indexOf(QFileInfo(fontPath).canonicalFilePath());
            }
            if (fontIndex < 0 || fontIndex >= m_soundFontIds.size())
                continue;

            const int bank = layerObject.value(QStringLiteral("bank")).toInt(0);
            const int program = layerObject.value(QStringLiteral("program")).toInt(0);
            const int synthChannel = allocateSynthChannel();
            if (synthChannel < 0)
                break;

            const int fontId = m_soundFontIds.at(fontIndex);
            if (fluid_synth_program_select(m_synth, synthChannel, fontId, bank, program) != FLUID_OK)
                continue;

            InstrumentLayer layer;
            layer.synthChannel = synthChannel;
            layer.soundFontId = fontId;
            layer.bank = bank;
            layer.program = program;
            layer.volume = std::clamp(layerObject.value(QStringLiteral("volume")).toDouble(1.0), 0.0, 1.0);
            layer.pan = std::clamp(layerObject.value(QStringLiteral("pan")).toDouble(0.5), 0.0, 1.0);
            layer.muted = layerObject.value(QStringLiteral("muted")).toBool(false);
            layer.solo = layerObject.value(QStringLiteral("solo")).toBool(false);
            layer.lowKey = std::clamp(layerObject.value(QStringLiteral("lowKey")).toInt(0), 0, 127);
            layer.highKey = std::clamp(layerObject.value(QStringLiteral("highKey")).toInt(127), 0, 127);
            layer.reverbSend = std::clamp(layerObject.value(QStringLiteral("reverbSend")).toInt(ReverbTrimNeutral), 0, 127);
            layer.chorusSend = std::clamp(layerObject.value(QStringLiteral("chorusSend")).toInt(0), 0, 127);
            layer.ampAttackScale = std::clamp(layerObject.value(QStringLiteral("ampAttackScale")).toDouble(1.0), 0.125, 8.0);
            layer.ampDecayScale = std::clamp(layerObject.value(QStringLiteral("ampDecayScale")).toDouble(1.0), 0.125, 8.0);
            layer.ampSustainDb = std::clamp(layerObject.value(QStringLiteral("ampSustainDb")).toDouble(0.0), 0.0, 48.0);
            layer.ampReleaseScale = std::clamp(layerObject.value(QStringLiteral("ampReleaseScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterAttackScale = std::clamp(layerObject.value(QStringLiteral("filterAttackScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterDecayScale = std::clamp(layerObject.value(QStringLiteral("filterDecayScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterSustainPercent = std::clamp(layerObject.value(QStringLiteral("filterSustainPercent")).toDouble(100.0), 0.0, 100.0);
            layer.filterReleaseScale = std::clamp(layerObject.value(QStringLiteral("filterReleaseScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterCutoffHz = std::clamp(layerObject.value(QStringLiteral("filterCutoffHz")).toDouble(20000.0), 20.0, 20000.0);
            layer.filterResonanceCb = std::clamp(layerObject.value(QStringLiteral("filterResonanceCb")).toDouble(0.0), 0.0, 960.0);
            layer.filterEnvAmountCents = std::clamp(layerObject.value(QStringLiteral("filterEnvAmountCents")).toDouble(0.0), -12000.0, 12000.0);
            layer.vibratoRateScale = std::clamp(layerObject.value(QStringLiteral("vibratoRateScale")).toDouble(1.0), 0.1, 10.0);
            layer.vibratoDepthCents = std::clamp(layerObject.value(QStringLiteral("vibratoDepthCents")).toDouble(0.0), 0.0, 1200.0);
            layer.transposeSemitones = std::clamp(layerObject.value(QStringLiteral("transposeSemitones")).toDouble(0.0), -24.0, 24.0);
            layer.fineTuneCents = std::clamp(layerObject.value(QStringLiteral("fineTuneCents")).toDouble(0.0), -100.0, 100.0);
            layer.soundFontName = fontName;
            layer.soundFontPath = m_soundFontPaths.value(fontIndex, fontPath);

            fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, fontId);
            if (soundFont) {
                fluid_preset_t *preset = fluid_sfont_get_preset(soundFont, bank, program);
                if (preset)
                    layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
            }
            if (layer.presetName.isEmpty())
                layer.presetName = QString("Programa %1").arg(program);
            m_tracks[trackIndex].layers.append(layer);
        }
    }

    // Solo permanece exclusivo também ao importar cenas externas.
    bool trackSoloAssigned = false;
    for (Track &track : m_tracks) {
        if (track.solo) {
            if (trackSoloAssigned)
                track.solo = false;
            else
                trackSoloAssigned = true;
        }

        // Solo de instrumento é exclusivo dentro de cada faixa, independentemente
        // de a própria faixa estar em solo global.
        bool layerSoloAssigned = false;
        for (InstrumentLayer &layer : track.layers) {
            if (!layer.solo)
                continue;
            if (layerSoloAssigned)
                layer.solo = false;
            else
                layerSoloAssigned = true;
        }
    }

    if (m_tracks.isEmpty()) {
        Track defaultTrack;
        defaultTrack.id = m_nextTrackId++;
        defaultTrack.name = QStringLiteral("Faixa 1");
        defaultTrack.midiChannel = 0;
        m_tracks.append(defaultTrack);
    }

    const QString activeFont = scene.value(QStringLiteral("soundFont")).toString();
    if (!activeFont.isEmpty() && m_soundFonts.contains(activeFont))
        activateSoundFont(activeFont);

    applyAllTrackMix();
}

bool StudioController::loadScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"), QStringLiteral("O nome informado não é válido."));
        return false;
    }

    QFile file(scenesDirectory() + "/" + safeName + ".json");
    if (!file.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), file.errorString());
        return false;
    }
    if (file.size() > 8 * 1024 * 1024) {
        reportError(QStringLiteral("Cena muito grande"), QStringLiteral("O limite para uma cena é de 8 MB."));
        return false;
    }

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Cena inválida"), error.errorString());
        return false;
    }

    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    if (!m_synth) {
        startEngine();
        if (!m_synth) {
            reportError(QStringLiteral("Falha ao carregar cena"),
                        QStringLiteral("Não foi possível iniciar o motor para restaurar os instrumentos."));
            return false;
        }
    }

    applyScene(document.object());
    qCInfo(lcStudioScenes) << "Cena carregada:" << safeName;
    setStatus("Cena carregada: " + safeName);
    return true;
}

bool StudioController::renameScene(const QString &oldName, const QString &newName)
{
    const QString safeOldName = oldName.trimmed();
    const QString safeNewName = newName.trimmed();
    if (!isValidSceneName(safeOldName) || !isValidSceneName(safeNewName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }
    if (safeOldName == safeNewName)
        return true;

    const QString oldPath = scenesDirectory() + "/" + safeOldName + ".json";
    const QString newPath = scenesDirectory() + "/" + safeNewName + ".json";
    if (!QFile::exists(oldPath)) {
        reportError(QStringLiteral("Cena não encontrada"), safeOldName);
        return false;
    }
    if (QFile::exists(newPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(safeNewName));
        return false;
    }
    if (!QFile::rename(oldPath, newPath)) {
        reportError(QStringLiteral("Falha ao renomear cena"),
                    QStringLiteral("Não foi possível renomear a cena selecionada."));
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena renomeada: %1").arg(safeNewName));
    return true;
}

bool StudioController::duplicateScene(const QString &sourceName, const QString &newName)
{
    const QString safeSourceName = sourceName.trimmed();
    const QString safeNewName = newName.trimmed();
    if (!isValidSceneName(safeSourceName) || !isValidSceneName(safeNewName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }

    QFile source(scenesDirectory() + "/" + safeSourceName + ".json");
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(contents, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Cena inválida"), parseError.errorString());
        return false;
    }
    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    const QString destinationPath = scenesDirectory() + "/" + safeNewName + ".json";
    if (QFile::exists(destinationPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(safeNewName));
        return false;
    }

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao duplicar cena"), destination.errorString());
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena duplicada: %1").arg(safeNewName));
    return true;
}

bool StudioController::exportScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"), safeName);
        return false;
    }

    QFile source(scenesDirectory() + "/" + safeName + ".json");
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();

    QString destinationPath = QFileDialog::getSaveFileName(
        nullptr, QStringLiteral("Exportar cena"),
        QDir::homePath() + "/" + safeName + ".json",
        QStringLiteral("Arquivos de cena (*.json)"));
    if (destinationPath.isEmpty())
        return false;
    if (QFileInfo(destinationPath).suffix().isEmpty())
        destinationPath += QStringLiteral(".json");

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao exportar cena"), destination.errorString());
        return false;
    }

    setStatus(QStringLiteral("Cena exportada: %1").arg(destinationPath));
    return true;
}

bool StudioController::importScene()
{
    const QString sourcePath = QFileDialog::getOpenFileName(
        nullptr, QStringLiteral("Importar cena"),
        QDir::homePath(),
        QStringLiteral("Arquivos de cena (*.json)"));
    if (sourcePath.isEmpty())
        return false;

    const QFileInfo sourceInfo(sourcePath);
    if (sourceInfo.size() > 8 * 1024 * 1024) {
        reportError(QStringLiteral("Arquivo de cena muito grande"),
                    QStringLiteral("O limite para importar uma cena é de 8 MB."));
        return false;
    }

    QFile source(sourcePath);
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Falha ao abrir arquivo de cena"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(contents, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Arquivo de cena inválido"), parseError.errorString());
        return false;
    }

    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    const QString importedName = sourceInfo.completeBaseName();
    if (!isValidSceneName(importedName)) {
        reportError(QStringLiteral("Nome de arquivo inválido"),
                    QStringLiteral("Renomeie o arquivo para usar apenas letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }

    if (!QDir().mkpath(scenesDirectory())) {
        reportError(QStringLiteral("Falha ao importar cena"),
                    QStringLiteral("Não foi possível criar a pasta de cenas."));
        return false;
    }
    const QString destinationPath = scenesDirectory() + "/" + importedName + ".json";
    if (QFile::exists(destinationPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(importedName));
        return false;
    }

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao importar cena"), destination.errorString());
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena importada: %1").arg(importedName));
    return true;
}

void StudioController::saveScene(const QString &name)
{
    if (!m_synth) {
        setStatus("Ligue o motor antes de salvar uma cena");
        return;
    }

    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use de 1 a 64 caracteres: letras sem acento, números, espaços, hífen ou sublinhado."));
        return;
    }
    if (!QDir().mkpath(scenesDirectory())) {
        reportError(QStringLiteral("Falha ao salvar cena"),
                    QStringLiteral("Não foi possível criar a pasta de cenas."));
        return;
    }

    QSaveFile file(scenesDirectory() + "/" + safeName + ".json");
    if (!file.open(QIODevice::WriteOnly)) {
        reportError(QStringLiteral("Falha ao salvar cena"), file.errorString());
        return;
    }

    const QByteArray payload = QJsonDocument(captureScene()).toJson(QJsonDocument::Indented);
    if (file.write(payload) != payload.size() || !file.commit()) {
        reportError(QStringLiteral("Falha ao salvar cena"), file.errorString());
        return;
    }

    emit scenesChanged();
    qCInfo(lcStudioScenes) << "Cena salva:" << safeName;
    setStatus("Cena salva: " + safeName);
}

void StudioController::deleteScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("O nome informado não é válido."));
        return;
    }

    const QString path = scenesDirectory() + "/" + safeName + ".json";
    if (!QFile::remove(path)) {
        reportError(QStringLiteral("Falha ao excluir cena"),
                    QStringLiteral("Não foi possível excluir a cena selecionada."));
        return;
    }
    emit scenesChanged();
    setStatus("Cena removida: " + safeName);
}
