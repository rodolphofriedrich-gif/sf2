#include "../src/audio/AudioFxProcessor.h"

#include <QtTest>
#include <cmath>
#include <vector>

class AudioFxProcessorTests final : public QObject
{
    Q_OBJECT
private slots:
    void defaultLimiterPreventsClipping()
    {
        AudioFxProcessor processor;
        std::vector<float> left(256, 2.0f);
        std::vector<float> right(256, -2.0f);
        processor.processStereo(left.data(), right.data(), static_cast<int>(left.size()));
        for (std::size_t i = 0; i < left.size(); ++i) {
            QVERIFY(std::isfinite(left[i]));
            QVERIFY(std::isfinite(right[i]));
            QVERIFY(std::abs(left[i]) <= 0.9f);
            QVERIFY(std::abs(right[i]) <= 0.9f);
        }
    }

    void outputGainIsApplied()
    {
        AudioFxProcessor processor;
        processor.setEnabled(QStringLiteral("limiter"), false);
        processor.setParameter(QStringLiteral("outputGainDb"), -6.0);
        std::vector<float> left(64, 0.25f);
        std::vector<float> right(64, 0.25f);
        processor.processStereo(left.data(), right.data(), static_cast<int>(left.size()));
        QVERIFY(std::abs(left.back() - 0.12559f) < 0.002f);
        QVERIFY(std::abs(right.back() - 0.12559f) < 0.002f);
    }

    void delayProducesFiniteSignal()
    {
        AudioFxProcessor processor;
        processor.setEnabled(QStringLiteral("limiter"), false);
        processor.setEnabled(QStringLiteral("delay"), true);
        processor.setParameter(QStringLiteral("delayTimeMs"), 1.0);
        processor.setParameter(QStringLiteral("delayMix"), 0.5);
        std::vector<float> left(256, 0.0f);
        std::vector<float> right(256, 0.0f);
        left[0] = 0.5f;
        right[0] = 0.5f;
        processor.processStereo(left.data(), right.data(), static_cast<int>(left.size()));
        for (float sample : left) QVERIFY(std::isfinite(sample));
        for (float sample : right) QVERIFY(std::isfinite(sample));
        QVERIFY(left[44] != 0.0f);
    }

    void resetRestoresSafeDefaults()
    {
        AudioFxProcessor processor;
        processor.setEnabled(QStringLiteral("eq"), true);
        processor.setParameter(QStringLiteral("driveDb"), 12.0);
        processor.resetParameters();
        const QVariantMap values = processor.parameters();
        QCOMPARE(values.value(QStringLiteral("eq")).toBool(), false);
        QCOMPARE(values.value(QStringLiteral("limiter")).toBool(), true);
        QVERIFY(std::abs(values.value(QStringLiteral("driveDb")).toDouble()) < 1.0e-6);
    }

    void parametersAreClamped()
    {
        AudioFxProcessor processor;
        processor.setParameter(QStringLiteral("driveDb"), 100.0);
        processor.setParameter(QStringLiteral("delayFeedback"), 1.0);
        const QVariantMap values = processor.parameters();
        QCOMPARE(values.value(QStringLiteral("driveDb")).toDouble(), 24.0);
        QVERIFY(std::abs(values.value(QStringLiteral("delayFeedback")).toDouble() - 0.92) < 1.0e-6);
    }
};

QTEST_GUILESS_MAIN(AudioFxProcessorTests)
#include "AudioFxProcessorTests.moc"
