#pragma once

#include <atomic>
#include <vector>
#include <QString>
#include <QVariantMap>
#include <fluidsynth.h>

class AudioFxProcessor final
{
public:
    explicit AudioFxProcessor(double sampleRate = 44100.0);

    void setSynth(fluid_synth_t *synth) noexcept;
    void processStereo(float *left, float *right, int frames) noexcept;
    int render(int len, int nfx, float *fx[], int nout, float *out[]) noexcept;
    static int audioCallback(void *data, int len, int nfx, float *fx[],
                             int nout, float *out[]) noexcept;

    void setParameter(const QString &name, double value) noexcept;
    void setEnabled(const QString &name, bool enabled) noexcept;
    QVariantMap parameters() const;
    double peakDb() const noexcept;
    double rmsDb() const noexcept;
    double peakLeftDb() const noexcept;
    double peakRightDb() const noexcept;
    double rmsLeftDb() const noexcept;
    double rmsRightDb() const noexcept;
    void reset() noexcept;
    void resetParameters() noexcept;

private:
    static float dbToGain(float db) noexcept;
    static double gainToDb(float gain) noexcept;

    fluid_synth_t *m_synth = nullptr;
    const double m_sampleRate;

    std::atomic<bool> m_eqEnabled{false};
    std::atomic<bool> m_filtersEnabled{false};
    std::atomic<bool> m_gateEnabled{false};
    std::atomic<bool> m_compressorEnabled{false};
    std::atomic<bool> m_driveEnabled{false};
    std::atomic<bool> m_delayEnabled{false};
    std::atomic<bool> m_stereoEnabled{false};
    std::atomic<bool> m_limiterEnabled{true};

    std::atomic<float> m_inputGainDb{0.0f};
    std::atomic<float> m_outputGainDb{0.0f};
    std::atomic<float> m_highPassHz{25.0f};
    std::atomic<float> m_lowPassHz{20000.0f};
    std::atomic<float> m_lowEqDb{0.0f};
    std::atomic<float> m_midEqDb{0.0f};
    std::atomic<float> m_highEqDb{0.0f};
    std::atomic<float> m_gateThresholdDb{-60.0f};
    std::atomic<float> m_compressorThresholdDb{-18.0f};
    std::atomic<float> m_compressorRatio{3.0f};
    std::atomic<float> m_compressorAttackMs{10.0f};
    std::atomic<float> m_compressorReleaseMs{120.0f};
    std::atomic<float> m_driveDb{0.0f};
    std::atomic<float> m_delayTimeMs{280.0f};
    std::atomic<float> m_delayFeedback{0.25f};
    std::atomic<float> m_delayMix{0.2f};
    std::atomic<float> m_stereoWidth{1.0f};
    std::atomic<float> m_limiterCeilingDb{-1.0f};

    // Estado exclusivo da thread de síntese. O buffer é alocado antes do áudio iniciar.
    std::vector<float> m_delayLeft;
    std::vector<float> m_delayRight;
    std::size_t m_delayWrite = 0;
    float m_hpStateL = 0.0f, m_hpStateR = 0.0f;
    float m_lpStateL = 0.0f, m_lpStateR = 0.0f;
    float m_eqLowL = 0.0f, m_eqLowR = 0.0f;
    float m_eqHighL = 0.0f, m_eqHighR = 0.0f;
    float m_gateEnvelope = 0.0f;
    float m_compressorEnvelope = 0.0f;
    float m_limiterEnvelope = 0.0f;
    float m_limiterGain = 1.0f;
    std::atomic<float> m_peak{0.0f};
    std::atomic<float> m_rms{0.0f};
    std::atomic<float> m_peakLeft{0.0f};
    std::atomic<float> m_peakRight{0.0f};
    std::atomic<float> m_rmsLeft{0.0f};
    std::atomic<float> m_rmsRight{0.0f};
};
