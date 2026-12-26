#include "app/StudioController.h"

#include <QtTest>
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QStandardPaths>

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
