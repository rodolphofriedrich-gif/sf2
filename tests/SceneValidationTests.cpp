#include "app/StudioController.h"

#include <QtTest>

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
};

QTEST_MAIN(SceneValidationTests)
#include "SceneValidationTests.moc"
