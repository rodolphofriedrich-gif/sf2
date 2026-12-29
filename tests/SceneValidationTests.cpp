#include "app/StudioController.h"

#include <QtTest>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QStandardPaths>
#include <QJsonArray>
#include <QJsonObject>

class SceneValidationTests final : public QObject
{
    Q_OBJECT

private slots:
    void acceptsSafeNames_data()
    {
        QTest::addColumn<QString>("name");
        QTest::newRow("simple") << QStringLiteral("Piano");
        QTest::newRow("spaces") << QStringLiteral("Piano e Cordas");
        QTest::newRow("underscore") << QStringLiteral("Live_Set_01");
        QTest::newRow("hyphen") << QStringLiteral("Stage-Preset-2");
        QTest::newRow("maximum-length") << QString(64, QLatin1Char('A'));
    }

    void acceptsSafeNames()
    {
        QFETCH(QString, name);
        QVERIFY(StudioController::isValidSceneName(name));
    }

    void rejectsUnsafeNames_data()
    {
        QTest::addColumn<QString>("name");
        QTest::newRow("empty") << QString();
        QTest::newRow("dot") << QStringLiteral(".");
        QTest::newRow("dot-dot") << QStringLiteral("..");
        QTest::newRow("traversal") << QStringLiteral("../outside");
        QTest::newRow("slash") << QStringLiteral("folder/scene");
        QTest::newRow("backslash") << QStringLiteral("folder\\scene");
        QTest::newRow("colon") << QStringLiteral("scene:one");
        QTest::newRow("wildcard") << QStringLiteral("scene?.json");
        QTest::newRow("extension") << QStringLiteral("scene.json");
        QTest::newRow("accented") << QStringLiteral("Cordas Ágeis");
        QTest::newRow("too-long") << QString(65, QLatin1Char('B'));
        QTest::newRow("leading-space") << QStringLiteral(" Piano");
    }

    void rejectsUnsafeNames()
    {
        QFETCH(QString, name);
        QVERIFY(!StudioController::isValidSceneName(name));
    }

    void mixerTracksAreIndependentAndDynamic()
    {
        StudioController controller;
        QCOMPARE(controller.tracks().size(), 8);

        QVariantMap first = controller.tracks().at(0).toMap();
        QCOMPARE(first.value(QStringLiteral("name")).toString(), QStringLiteral("Faixa 1"));
        QCOMPARE(first.value(QStringLiteral("midiChannel")).toInt(), 0);

        // Duas faixas podem receber o mesmo canal MIDI sem compartilhar os faders.
        controller.setTrackMidiChannel(0, 4);
        controller.setTrackMidiChannel(1, 4);
        controller.setTrackVolume(0, 0.55);
        controller.setTrackVolume(1, 0.90);
        controller.setTrackPan(0, 0.25);
        auto tracks = controller.tracks();
        first = tracks.at(0).toMap();
        QVariantMap second = tracks.at(1).toMap();
        QCOMPARE(first.value(QStringLiteral("midiChannel")).toInt(), 4);
        QCOMPARE(second.value(QStringLiteral("midiChannel")).toInt(), 4);
        QVERIFY(qAbs(first.value(QStringLiteral("volume")).toDouble() - 0.55) < 0.001);
        QVERIFY(qAbs(second.value(QStringLiteral("volume")).toDouble() - 0.90) < 0.001);
        QVERIFY(qAbs(first.value(QStringLiteral("pan")).toDouble() - 0.25) < 0.001);

        controller.setTrackMidiChannel(0, -1);
        tracks = controller.tracks();
        first = tracks.at(0).toMap();
        QCOMPARE(first.value(QStringLiteral("midiChannel")).toInt(), -1);
        QCOMPARE(tracks.at(1).toMap().value(QStringLiteral("midiChannel")).toInt(), 4);

        controller.setTrackSolo(0, true);
        controller.setTrackSolo(1, true);
        tracks = controller.tracks();
        QVERIFY(!tracks.at(0).toMap().value(QStringLiteral("solo")).toBool());
        QVERIFY(tracks.at(1).toMap().value(QStringLiteral("solo")).toBool());

        const int added = controller.addTrack();
        QCOMPARE(added, 8);
        QCOMPARE(controller.tracks().size(), 9);
        controller.setTrackName(added, QStringLiteral("Strings"));
        QCOMPARE(controller.tracks().at(added).toMap().value(QStringLiteral("name")).toString(),
                 QStringLiteral("Strings"));

        controller.duplicateTrack(added);
        QCOMPARE(controller.tracks().size(), 10);
        const QVariantMap duplicate = controller.tracks().last().toMap();
        QCOMPARE(duplicate.value(QStringLiteral("name")).toString(), QStringLiteral("Strings (cópia)"));
        QVERIFY(duplicate.value(QStringLiteral("id")).toInt() !=
                controller.tracks().at(added).toMap().value(QStringLiteral("id")).toInt());

        controller.removeTrack(added);
        QCOMPARE(controller.tracks().size(), 9);
        QCOMPARE(controller.tracks().at(added).toMap().value(QStringLiteral("name")).toString(),
                 QStringLiteral("Strings (cópia)"));

        while (controller.tracks().size() < 16)
            QVERIFY(controller.addTrack() >= 0);
        QCOMPARE(controller.tracks().size(), 16);
        QCOMPARE(controller.addTrack(), -1);

        QSet<QString> names;
        for (const QVariant &value : controller.tracks()) {
            const QString name = value.toMap().value(QStringLiteral("name")).toString().toCaseFolded();
            QVERIFY(!names.contains(name));
            names.insert(name);
        }
    }

    void acceptsLegacyAndTrackSceneSchemas()
    {
        QJsonArray emptyChannels;
        QJsonArray muteArray;
        QJsonArray soloArray;
        for (int i = 0; i < 16; ++i) {
            emptyChannels.append(QJsonArray{});
            muteArray.append(false);
            soloArray.append(false);
        }

        QJsonObject legacy;
        legacy.insert(QStringLiteral("version"), 2);
        QJsonArray volumes, pans, reverbSends, chorusSends;
        for (int i = 0; i < 16; ++i) {
            volumes.append(0.8);
            pans.append(0.5);
            reverbSends.append(40.0 / 127.0);
            chorusSends.append(0.0);
        }
        legacy.insert(QStringLiteral("volumes"), volumes);
        legacy.insert(QStringLiteral("pans"), pans);
        legacy.insert(QStringLiteral("mutes"), muteArray);
        legacy.insert(QStringLiteral("solos"), soloArray);
        legacy.insert(QStringLiteral("reverbSends"), reverbSends);
        legacy.insert(QStringLiteral("chorusSends"), chorusSends);
        legacy.insert(QStringLiteral("channelLayers"), emptyChannels);
        QString error;
        QVERIFY2(StudioController::validateSceneObject(legacy, &error), qPrintable(error));

        QJsonObject instrument{
            {QStringLiteral("soundFont"), QStringLiteral("Piano.sf2")},
            {QStringLiteral("soundFontPath"), QStringLiteral("/tmp/Piano.sf2")},
            {QStringLiteral("bank"), 0},
            {QStringLiteral("program"), 0},
            {QStringLiteral("volume"), 1.0},
            {QStringLiteral("pan"), 0.5},
            {QStringLiteral("muted"), false},
            {QStringLiteral("solo"), false},
            {QStringLiteral("lowKey"), 0},
            {QStringLiteral("highKey"), 127},
            {QStringLiteral("reverbSend"), 64},
            {QStringLiteral("chorusSend"), 0}
        };
        QJsonObject track{
            {QStringLiteral("id"), 0},
            {QStringLiteral("name"), QStringLiteral("Piano")},
            {QStringLiteral("midiChannel"), -1},
            {QStringLiteral("volume"), 0.8},
            {QStringLiteral("pan"), 0.5},
            {QStringLiteral("muted"), false},
            {QStringLiteral("solo"), false},
            {QStringLiteral("reverbSend"), 40},
            {QStringLiteral("chorusSend"), 0},
            {QStringLiteral("layers"), QJsonArray{instrument}}
        };
        QJsonObject current{
            {QStringLiteral("version"), 3},
            {QStringLiteral("masterVolume"), 0.7},
            {QStringLiteral("reverb"), true},
            {QStringLiteral("chorus"), true},
            {QStringLiteral("tracks"), QJsonArray{track}}
        };
        QVERIFY2(StudioController::validateSceneObject(current, &error), qPrintable(error));

        QJsonObject instrumentV4 = instrument;
        instrumentV4.insert(QStringLiteral("ampAttackScale"), 1.5);
        instrumentV4.insert(QStringLiteral("ampDecayScale"), 0.75);
        instrumentV4.insert(QStringLiteral("ampSustainDb"), 6.0);
        instrumentV4.insert(QStringLiteral("ampReleaseScale"), 1.25);
        instrumentV4.insert(QStringLiteral("filterAttackScale"), 1.75);
        instrumentV4.insert(QStringLiteral("filterDecayScale"), 0.8);
        instrumentV4.insert(QStringLiteral("filterSustainPercent"), 65.0);
        instrumentV4.insert(QStringLiteral("filterReleaseScale"), 2.0);
        instrumentV4.insert(QStringLiteral("filterCutoffHz"), 4200.0);
        instrumentV4.insert(QStringLiteral("filterResonanceCb"), 120.0);
        instrumentV4.insert(QStringLiteral("filterEnvAmountCents"), 2400.0);
        instrumentV4.insert(QStringLiteral("vibratoRateScale"), 1.2);
        instrumentV4.insert(QStringLiteral("vibratoDepthCents"), 35.0);
        instrumentV4.insert(QStringLiteral("transposeSemitones"), -12.0);
        instrumentV4.insert(QStringLiteral("fineTuneCents"), 7.0);

        QJsonObject trackV4 = track;
        trackV4.insert(QStringLiteral("layers"), QJsonArray{instrumentV4});

        QJsonObject currentV4 = current;
        currentV4.insert(QStringLiteral("version"), 4);
        currentV4.insert(QStringLiteral("reverbRoomSize"), 0.35);
        currentV4.insert(QStringLiteral("reverbDamping"), 0.25);
        currentV4.insert(QStringLiteral("reverbWidth"), 85.0);
        currentV4.insert(QStringLiteral("reverbLevel"), 0.8);
        currentV4.insert(QStringLiteral("chorusVoices"), 4);
        currentV4.insert(QStringLiteral("chorusLevel"), 0.7);
        currentV4.insert(QStringLiteral("chorusSpeed"), 0.35);
        currentV4.insert(QStringLiteral("chorusDepth"), 6.0);
        currentV4.insert(QStringLiteral("chorusType"), 1);
        currentV4.insert(QStringLiteral("tracks"), QJsonArray{trackV4});
        QVERIFY2(StudioController::validateSceneObject(currentV4, &error), qPrintable(error));

        QJsonObject invalidLayerV4 = instrumentV4;
        invalidLayerV4.insert(QStringLiteral("filterCutoffHz"), 25000.0);
        QJsonObject invalidTrackV4 = trackV4;
        invalidTrackV4.insert(QStringLiteral("layers"), QJsonArray{invalidLayerV4});
        QJsonObject invalidV4 = currentV4;
        invalidV4.insert(QStringLiteral("tracks"), QJsonArray{invalidTrackV4});
        QVERIFY(!StudioController::validateSceneObject(invalidV4, &error));

        QJsonObject invalidEffectV4 = currentV4;
        invalidEffectV4.insert(QStringLiteral("chorusType"), 2);
        QVERIFY(!StudioController::validateSceneObject(invalidEffectV4, &error));

        QJsonObject currentV5 = currentV4;
        currentV5.insert(QStringLiteral("version"), 5);
        currentV5.insert(QStringLiteral("audioFx"), QJsonObject{
            {QStringLiteral("eq"), true},
            {QStringLiteral("limiter"), true},
            {QStringLiteral("driveDb"), 4.5},
            {QStringLiteral("limiterCeilingDb"), -1.2}
        });
        QVERIFY2(StudioController::validateSceneObject(currentV5, &error), qPrintable(error));

        QJsonObject unknownAudioFx = currentV5;
        QJsonObject unknownParameters = currentV5.value(QStringLiteral("audioFx")).toObject();
        unknownParameters.insert(QStringLiteral("unknownEffect"), true);
        unknownAudioFx.insert(QStringLiteral("audioFx"), unknownParameters);
        QVERIFY(!StudioController::validateSceneObject(unknownAudioFx, &error));

        QJsonObject outOfRangeAudioFx = currentV5;
        QJsonObject outOfRangeParameters = currentV5.value(QStringLiteral("audioFx")).toObject();
        outOfRangeParameters.insert(QStringLiteral("limiterCeilingDb"), 2.0);
        outOfRangeAudioFx.insert(QStringLiteral("audioFx"), outOfRangeParameters);
        QVERIFY(!StudioController::validateSceneObject(outOfRangeAudioFx, &error));

        QJsonObject invalidTrack = track;
        invalidTrack.insert(QStringLiteral("midiChannel"), 16);
        QJsonObject invalid = current;
        invalid.insert(QStringLiteral("tracks"), QJsonArray{invalidTrack});
        QVERIFY(!StudioController::validateSceneObject(invalid, &error));

        QJsonObject duplicateTrack = track;
        duplicateTrack.insert(QStringLiteral("id"), 1);
        QJsonObject duplicated = current;
        duplicated.insert(QStringLiteral("tracks"), QJsonArray{track, duplicateTrack});
        QVERIFY(!StudioController::validateSceneObject(duplicated, &error));
    }

    void renamesAndDuplicatesScenesSafely()
    {
        QStandardPaths::setTestModeEnabled(true);
        QCoreApplication::setOrganizationName(QStringLiteral("FluidSynthStudioTests"));
        QCoreApplication::setApplicationName(QStringLiteral("SceneValidation"));

        const QString appData = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        const QString scenesPath = appData + QStringLiteral("/scenes");
        QDir(appData).removeRecursively();
        QVERIFY(QDir().mkpath(scenesPath));

        const QByteArray json = R"({"version":2,"volumes":[0.5]})";
        QFile source(scenesPath + QStringLiteral("/source.json"));
        QVERIFY(source.open(QIODevice::WriteOnly));
        QCOMPARE(source.write(json), static_cast<qint64>(json.size()));
        source.close();

        StudioController controller;
        QVERIFY(controller.renameScene(QStringLiteral("source"), QStringLiteral("renamed")));
        QVERIFY(QFile::exists(scenesPath + QStringLiteral("/renamed.json")));
        QVERIFY(!QFile::exists(scenesPath + QStringLiteral("/source.json")));

        QVERIFY(controller.duplicateScene(QStringLiteral("renamed"), QStringLiteral("copy")));
        QFile copy(scenesPath + QStringLiteral("/copy.json"));
        QVERIFY(copy.open(QIODevice::ReadOnly));
        QCOMPARE(copy.readAll(), json);

        QVERIFY(!controller.duplicateScene(QStringLiteral("renamed"), QStringLiteral("copy")));
        QVERIFY(!controller.renameScene(QStringLiteral("../renamed"), QStringLiteral("unsafe")));
    }
};

QTEST_MAIN(SceneValidationTests)
#include "SceneValidationTests.moc"
