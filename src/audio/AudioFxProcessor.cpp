#include "AudioFxProcessor.h"

#include <algorithm>
#include <cmath>
#include <limits>

namespace {
constexpr float kPi = 3.14159265358979323846f;
constexpr float kSilenceDb = -90.0f;

float onePoleCoefficient(float cutoff, double sampleRate) noexcept
{
    const float safeCutoff = std::clamp(cutoff, 5.0f,
                                        static_cast<float>(sampleRate * 0.45));
    return 1.0f - std::exp(-2.0f * kPi * safeCutoff /
                          static_cast<float>(sampleRate));
}

float envelopeCoefficient(float milliseconds, double sampleRate) noexcept
{
    const float seconds = std::max(0.1f, milliseconds) * 0.001f;
    return 1.0f - std::exp(-1.0f /
                          (seconds * static_cast<float>(sampleRate)));
}
}

AudioFxProcessor::AudioFxProcessor(double sampleRate)
    : m_sampleRate(std::max(8000.0, sampleRate)),
      m_delayLeft(static_cast<std::size_t>(m_sampleRate * 2.0), 0.0f),
      m_delayRight(static_cast<std::size_t>(m_sampleRate * 2.0), 0.0f)
{
}

void AudioFxProcessor::setSynth(fluid_synth_t *synth) noexcept
{
    m_synth = synth;
}

void AudioFxProcessor::resetParameters() noexcept
{
    m_eqEnabled.store(false);
    m_filtersEnabled.store(false);
    m_gateEnabled.store(false);
    m_compressorEnabled.store(false);
    m_driveEnabled.store(false);
    m_delayEnabled.store(false);
    m_stereoEnabled.store(false);
    m_limiterEnabled.store(true);
    m_inputGainDb.store(0.0f);
    m_outputGainDb.store(0.0f);
    m_highPassHz.store(25.0f);
    m_lowPassHz.store(20000.0f);
    m_lowEqDb.store(0.0f);
    m_midEqDb.store(0.0f);
    m_highEqDb.store(0.0f);
    m_gateThresholdDb.store(-60.0f);
    m_compressorThresholdDb.store(-18.0f);
    m_compressorRatio.store(3.0f);
    m_compressorAttackMs.store(10.0f);
    m_compressorReleaseMs.store(120.0f);
    m_driveDb.store(0.0f);
    m_delayTimeMs.store(280.0f);
    m_delayFeedback.store(0.25f);
    m_delayMix.store(0.2f);
    m_stereoWidth.store(1.0f);
    m_limiterCeilingDb.store(-1.0f);
    // Não tocar nos estados temporais aqui: a cena pode ser aplicada enquanto
    // a thread de síntese está ativa. Os parâmetros são atômicos; o estado DSP
    // permanece exclusivo da thread de áudio.
}

float AudioFxProcessor::dbToGain(float db) noexcept
{
    return std::pow(10.0f, db / 20.0f);
}

double AudioFxProcessor::gainToDb(float gain) noexcept
{
    if (!std::isfinite(gain) || gain <= 0.0000316f)
        return kSilenceDb;
    return 20.0 * std::log10(static_cast<double>(gain));
}

int AudioFxProcessor::audioCallback(void *data, int len, int nfx, float *fx[],
                                    int nout, float *out[]) noexcept
{
    if (!data)
        return FLUID_FAILED;
    return static_cast<AudioFxProcessor *>(data)->render(len, nfx, fx, nout, out);
}

int AudioFxProcessor::render(int len, int nfx, float *fx[], int nout,
                              float *out[]) noexcept
{
    if (!m_synth || len < 0 || nout < 2 || !out || !out[0] || !out[1])
        return FLUID_FAILED;

    if (!fx || nfx == 0) {
        if (fluid_synth_process(m_synth, len, nout, out, nout, out) != FLUID_OK)
            return FLUID_FAILED;
    } else {
        if (fluid_synth_process(m_synth, len, nfx, fx, nout, out) != FLUID_OK)
            return FLUID_FAILED;
    }

    // O FluidSynth entrega o sinal seco em out e os retornos de Reverb/Chorus
    // em fx. Somamos os pares estéreo antes da cadeia master.
    if (fx && nfx > 0) {
        for (int channel = 0; channel + 1 < nfx; channel += 2) {
            const bool aliasesDryOutput =
                fx[channel] == out[0] || fx[channel] == out[1] ||
                fx[channel + 1] == out[0] || fx[channel + 1] == out[1];
            if (fx[channel] && fx[channel + 1] && !aliasesDryOutput) {
                for (int frame = 0; frame < len; ++frame) {
                    out[0][frame] += fx[channel][frame];
                    out[1][frame] += fx[channel + 1][frame];
                }
            }
        }
    }

    processStereo(out[0], out[1], len);
    return FLUID_OK;
}

void AudioFxProcessor::processStereo(float *left, float *right, int frames) noexcept
{
    if (!left || !right || frames <= 0)
        return;

    const bool eq = m_eqEnabled.load(std::memory_order_relaxed);
    const bool filters = m_filtersEnabled.load(std::memory_order_relaxed);
    const bool gate = m_gateEnabled.load(std::memory_order_relaxed);
    const bool compressor = m_compressorEnabled.load(std::memory_order_relaxed);
    const bool drive = m_driveEnabled.load(std::memory_order_relaxed);
    const bool delay = m_delayEnabled.load(std::memory_order_relaxed);
    const bool stereo = m_stereoEnabled.load(std::memory_order_relaxed);
    const bool limiter = m_limiterEnabled.load(std::memory_order_relaxed);

    const float inputGain = dbToGain(m_inputGainDb.load(std::memory_order_relaxed));
    const float outputGain = dbToGain(m_outputGainDb.load(std::memory_order_relaxed));
    const float hpHz = m_highPassHz.load(std::memory_order_relaxed);
    const float lpHz = m_lowPassHz.load(std::memory_order_relaxed);
    const float lowGain = dbToGain(m_lowEqDb.load(std::memory_order_relaxed));
    const float midGain = dbToGain(m_midEqDb.load(std::memory_order_relaxed));
    const float highGain = dbToGain(m_highEqDb.load(std::memory_order_relaxed));
    const float gateThreshold = dbToGain(m_gateThresholdDb.load(std::memory_order_relaxed));
    const float compThreshold = dbToGain(m_compressorThresholdDb.load(std::memory_order_relaxed));
    const float compRatio = std::max(1.0f, m_compressorRatio.load(std::memory_order_relaxed));
    const float compAttack = envelopeCoefficient(
        m_compressorAttackMs.load(std::memory_order_relaxed), m_sampleRate);
    const float compRelease = envelopeCoefficient(
        m_compressorReleaseMs.load(std::memory_order_relaxed), m_sampleRate);
    const float driveGain = dbToGain(m_driveDb.load(std::memory_order_relaxed));
    const float driveNorm = std::max(0.0001f, std::tanh(driveGain));
    const float delayFeedback = m_delayFeedback.load(std::memory_order_relaxed);
    const float delayMix = m_delayMix.load(std::memory_order_relaxed);
    const float stereoWidth = m_stereoWidth.load(std::memory_order_relaxed);
    const float limiterCeiling = dbToGain(m_limiterCeilingDb.load(std::memory_order_relaxed));

    const float hpCoeff = onePoleCoefficient(hpHz, m_sampleRate);
    const float lpCoeff = onePoleCoefficient(lpHz, m_sampleRate);
    const float eqLowCoeff = onePoleCoefficient(220.0f, m_sampleRate);
    const float eqHighCoeff = onePoleCoefficient(2600.0f, m_sampleRate);
    const float gateAttack = envelopeCoefficient(3.0f, m_sampleRate);
    const float gateRelease = envelopeCoefficient(90.0f, m_sampleRate);
    const float limiterRelease = envelopeCoefficient(80.0f, m_sampleRate);

    const std::size_t delayCapacity = m_delayLeft.size();
    const auto requestedDelay = static_cast<std::size_t>(
        std::clamp(m_delayTimeMs.load(std::memory_order_relaxed), 1.0f, 1900.0f)
        * 0.001f * static_cast<float>(m_sampleRate));
    const std::size_t delaySamples = std::clamp<std::size_t>(
        requestedDelay, 1, delayCapacity - 1);

    double sumSquares = 0.0;
    double sumSquaresLeft = 0.0;
    double sumSquaresRight = 0.0;
    float blockPeak = 0.0f;
    float blockPeakLeft = 0.0f;
    float blockPeakRight = 0.0f;

    for (int i = 0; i < frames; ++i) {
        float l = left[i] * inputGain;
        float r = right[i] * inputGain;

        if (filters) {
            m_hpStateL += hpCoeff * (l - m_hpStateL);
            m_hpStateR += hpCoeff * (r - m_hpStateR);
            l -= m_hpStateL;
            r -= m_hpStateR;
            m_lpStateL += lpCoeff * (l - m_lpStateL);
            m_lpStateR += lpCoeff * (r - m_lpStateR);
            l = m_lpStateL;
            r = m_lpStateR;
        }

        if (eq) {
            m_eqLowL += eqLowCoeff * (l - m_eqLowL);
            m_eqLowR += eqLowCoeff * (r - m_eqLowR);
            m_eqHighL += eqHighCoeff * (l - m_eqHighL);
            m_eqHighR += eqHighCoeff * (r - m_eqHighR);
            const float lowL = m_eqLowL;
            const float lowR = m_eqLowR;
            const float highL = l - m_eqHighL;
            const float highR = r - m_eqHighR;
            const float midL = l - lowL - highL;
            const float midR = r - lowR - highR;
            l = lowL * lowGain + midL * midGain + highL * highGain;
            r = lowR * lowGain + midR * midGain + highR * highGain;
        }

        if (gate) {
            const float level = std::max(std::abs(l), std::abs(r));
            const float coefficient = level > m_gateEnvelope ? gateAttack : gateRelease;
            m_gateEnvelope += coefficient * (level - m_gateEnvelope);
            const float attenuation = m_gateEnvelope < gateThreshold
                ? std::clamp(m_gateEnvelope / std::max(gateThreshold, 0.00001f), 0.0f, 1.0f)
                : 1.0f;
            l *= attenuation;
            r *= attenuation;
        }

        if (compressor) {
            const float level = std::max(std::abs(l), std::abs(r));
            const float coefficient = level > m_compressorEnvelope ? compAttack : compRelease;
            m_compressorEnvelope += coefficient * (level - m_compressorEnvelope);
            if (m_compressorEnvelope > compThreshold) {
                const float compressed = compThreshold * std::pow(
                    m_compressorEnvelope / std::max(compThreshold, 0.00001f),
                    1.0f / compRatio);
                const float gain = compressed / std::max(m_compressorEnvelope, 0.00001f);
                l *= gain;
                r *= gain;
            }
        }

        if (drive) {
            l = std::tanh(l * driveGain) / driveNorm;
            r = std::tanh(r * driveGain) / driveNorm;
        }

        if (delay) {
            const std::size_t readIndex = (m_delayWrite + delayCapacity - delaySamples) % delayCapacity;
            const float delayedL = m_delayLeft[readIndex];
            const float delayedR = m_delayRight[readIndex];
            m_delayLeft[m_delayWrite] = l + delayedR * delayFeedback;
            m_delayRight[m_delayWrite] = r + delayedL * delayFeedback;
            l = l * (1.0f - delayMix) + delayedL * delayMix;
            r = r * (1.0f - delayMix) + delayedR * delayMix;
            m_delayWrite = (m_delayWrite + 1) % delayCapacity;
        }

        if (stereo) {
            const float mid = (l + r) * 0.5f;
            const float side = (l - r) * 0.5f * stereoWidth;
            l = mid + side;
            r = mid - side;
        }

        l *= outputGain;
        r *= outputGain;

        if (limiter) {
            const float peak = std::max(std::abs(l), std::abs(r));
            if (peak > m_limiterEnvelope)
                m_limiterEnvelope = peak;
            else
                m_limiterEnvelope += limiterRelease * (peak - m_limiterEnvelope);
            const float targetGain = m_limiterEnvelope > limiterCeiling
                ? limiterCeiling / std::max(m_limiterEnvelope, 0.00001f) : 1.0f;
            if (targetGain < m_limiterGain)
                m_limiterGain = targetGain;
            else
                m_limiterGain += limiterRelease * (targetGain - m_limiterGain);
            l *= m_limiterGain;
            r *= m_limiterGain;
        } else {
            m_limiterEnvelope = 0.0f;
            m_limiterGain = 1.0f;
        }

        left[i] = l;
        right[i] = r;
        blockPeakLeft = std::max(blockPeakLeft, std::abs(l));
        blockPeakRight = std::max(blockPeakRight, std::abs(r));
        blockPeak = std::max(blockPeak, std::max(blockPeakLeft, blockPeakRight));
        sumSquaresLeft += static_cast<double>(l) * l;
        sumSquaresRight += static_cast<double>(r) * r;
        sumSquares += static_cast<double>(l) * l + static_cast<double>(r) * r;
    }

    m_peak.store(blockPeak, std::memory_order_relaxed);
    m_rms.store(static_cast<float>(std::sqrt(sumSquares / (2.0 * frames))),
                std::memory_order_relaxed);
    m_peakLeft.store(blockPeakLeft, std::memory_order_relaxed);
    m_peakRight.store(blockPeakRight, std::memory_order_relaxed);
    m_rmsLeft.store(static_cast<float>(std::sqrt(sumSquaresLeft / frames)),
                    std::memory_order_relaxed);
    m_rmsRight.store(static_cast<float>(std::sqrt(sumSquaresRight / frames)),
                     std::memory_order_relaxed);
}

void AudioFxProcessor::setParameter(const QString &name, double value) noexcept
{
    if (!std::isfinite(value))
        return;
    const float v = static_cast<float>(value);
    if (name == QStringLiteral("inputGainDb")) m_inputGainDb.store(std::clamp(v, -24.0f, 24.0f));
    else if (name == QStringLiteral("outputGainDb")) m_outputGainDb.store(std::clamp(v, -24.0f, 12.0f));
    else if (name == QStringLiteral("highPassHz")) m_highPassHz.store(std::clamp(v, 20.0f, 1000.0f));
    else if (name == QStringLiteral("lowPassHz")) m_lowPassHz.store(std::clamp(v, 1000.0f, 20000.0f));
    else if (name == QStringLiteral("lowEqDb")) m_lowEqDb.store(std::clamp(v, -12.0f, 12.0f));
    else if (name == QStringLiteral("midEqDb")) m_midEqDb.store(std::clamp(v, -12.0f, 12.0f));
    else if (name == QStringLiteral("highEqDb")) m_highEqDb.store(std::clamp(v, -12.0f, 12.0f));
    else if (name == QStringLiteral("gateThresholdDb")) m_gateThresholdDb.store(std::clamp(v, -80.0f, -12.0f));
    else if (name == QStringLiteral("compressorThresholdDb")) m_compressorThresholdDb.store(std::clamp(v, -48.0f, 0.0f));
    else if (name == QStringLiteral("compressorRatio")) m_compressorRatio.store(std::clamp(v, 1.0f, 20.0f));
    else if (name == QStringLiteral("compressorAttackMs")) m_compressorAttackMs.store(std::clamp(v, 0.1f, 100.0f));
    else if (name == QStringLiteral("compressorReleaseMs")) m_compressorReleaseMs.store(std::clamp(v, 10.0f, 1000.0f));
    else if (name == QStringLiteral("driveDb")) m_driveDb.store(std::clamp(v, 0.0f, 24.0f));
    else if (name == QStringLiteral("delayTimeMs")) m_delayTimeMs.store(std::clamp(v, 1.0f, 1900.0f));
    else if (name == QStringLiteral("delayFeedback")) m_delayFeedback.store(std::clamp(v, 0.0f, 0.92f));
    else if (name == QStringLiteral("delayMix")) m_delayMix.store(std::clamp(v, 0.0f, 1.0f));
    else if (name == QStringLiteral("stereoWidth")) m_stereoWidth.store(std::clamp(v, 0.0f, 2.0f));
    else if (name == QStringLiteral("limiterCeilingDb")) m_limiterCeilingDb.store(std::clamp(v, -12.0f, 0.0f));
}

void AudioFxProcessor::setEnabled(const QString &name, bool enabled) noexcept
{
    if (name == QStringLiteral("eq")) m_eqEnabled.store(enabled);
    else if (name == QStringLiteral("filters")) m_filtersEnabled.store(enabled);
    else if (name == QStringLiteral("gate")) m_gateEnabled.store(enabled);
    else if (name == QStringLiteral("compressor")) m_compressorEnabled.store(enabled);
    else if (name == QStringLiteral("drive")) m_driveEnabled.store(enabled);
    else if (name == QStringLiteral("delay")) m_delayEnabled.store(enabled);
    else if (name == QStringLiteral("stereo")) m_stereoEnabled.store(enabled);
    else if (name == QStringLiteral("limiter")) m_limiterEnabled.store(enabled);
}

QVariantMap AudioFxProcessor::parameters() const
{
    return {
        {QStringLiteral("eq"), m_eqEnabled.load()},
        {QStringLiteral("filters"), m_filtersEnabled.load()},
        {QStringLiteral("gate"), m_gateEnabled.load()},
        {QStringLiteral("compressor"), m_compressorEnabled.load()},
        {QStringLiteral("drive"), m_driveEnabled.load()},
        {QStringLiteral("delay"), m_delayEnabled.load()},
        {QStringLiteral("stereo"), m_stereoEnabled.load()},
        {QStringLiteral("limiter"), m_limiterEnabled.load()},
        {QStringLiteral("inputGainDb"), m_inputGainDb.load()},
        {QStringLiteral("outputGainDb"), m_outputGainDb.load()},
        {QStringLiteral("highPassHz"), m_highPassHz.load()},
        {QStringLiteral("lowPassHz"), m_lowPassHz.load()},
        {QStringLiteral("lowEqDb"), m_lowEqDb.load()},
        {QStringLiteral("midEqDb"), m_midEqDb.load()},
        {QStringLiteral("highEqDb"), m_highEqDb.load()},
        {QStringLiteral("gateThresholdDb"), m_gateThresholdDb.load()},
        {QStringLiteral("compressorThresholdDb"), m_compressorThresholdDb.load()},
        {QStringLiteral("compressorRatio"), m_compressorRatio.load()},
        {QStringLiteral("compressorAttackMs"), m_compressorAttackMs.load()},
        {QStringLiteral("compressorReleaseMs"), m_compressorReleaseMs.load()},
        {QStringLiteral("driveDb"), m_driveDb.load()},
        {QStringLiteral("delayTimeMs"), m_delayTimeMs.load()},
        {QStringLiteral("delayFeedback"), m_delayFeedback.load()},
        {QStringLiteral("delayMix"), m_delayMix.load()},
        {QStringLiteral("stereoWidth"), m_stereoWidth.load()},
        {QStringLiteral("limiterCeilingDb"), m_limiterCeilingDb.load()}
    };
}

double AudioFxProcessor::peakDb() const noexcept
{
    return gainToDb(m_peak.load(std::memory_order_relaxed));
}

double AudioFxProcessor::rmsDb() const noexcept
{
    return gainToDb(m_rms.load(std::memory_order_relaxed));
}

double AudioFxProcessor::peakLeftDb() const noexcept
{
    return gainToDb(m_peakLeft.load(std::memory_order_relaxed));
}

double AudioFxProcessor::peakRightDb() const noexcept
{
    return gainToDb(m_peakRight.load(std::memory_order_relaxed));
}

double AudioFxProcessor::rmsLeftDb() const noexcept
{
    return gainToDb(m_rmsLeft.load(std::memory_order_relaxed));
}

double AudioFxProcessor::rmsRightDb() const noexcept
{
    return gainToDb(m_rmsRight.load(std::memory_order_relaxed));
}

void AudioFxProcessor::reset() noexcept
{
    std::fill(m_delayLeft.begin(), m_delayLeft.end(), 0.0f);
    std::fill(m_delayRight.begin(), m_delayRight.end(), 0.0f);
    m_delayWrite = 0;
    m_hpStateL = m_hpStateR = m_lpStateL = m_lpStateR = 0.0f;
    m_eqLowL = m_eqLowR = m_eqHighL = m_eqHighR = 0.0f;
    m_gateEnvelope = m_compressorEnvelope = 0.0f;
    m_limiterEnvelope = 0.0f;
    m_limiterGain = 1.0f;
    m_peak.store(0.0f);
    m_rms.store(0.0f);
    m_peakLeft.store(0.0f);
    m_peakRight.store(0.0f);
    m_rmsLeft.store(0.0f);
    m_rmsRight.store(0.0f);
}
