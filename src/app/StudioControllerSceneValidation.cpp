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

bool StudioController::isValidSceneName(const QString &name)
{
    static const QRegularExpression safeName(QStringLiteral("^[A-Za-z0-9 _-]{1,64}$"));
    return name == name.trimmed() && safeName.match(name).hasMatch();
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
