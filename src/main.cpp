#include "app/StudioController.h"
#include <QApplication>
#include <QCommandLineParser>
#include <QTimer>
#include <QCoreApplication>
#include <QDebug>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QUrl>

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("FluidSynth Studio Linux"));
    QCoreApplication::setOrganizationName(QStringLiteral("SF Studio"));
    QCoreApplication::setApplicationVersion(QStringLiteral("0.4.1"));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("Workstation SoundFont MIDI para Linux"));
    parser.addHelpOption();
    parser.addVersionOption();
    QCommandLineOption soundFontOption({QStringLiteral("s"), QStringLiteral("soundfont")},
                                       QStringLiteral("Carrega um SoundFont SF2/SF3 ao iniciar."),
                                       QStringLiteral("arquivo"));
    QCommandLineOption sceneOption({QStringLiteral("c"), QStringLiteral("scene")},
                                   QStringLiteral("Carrega uma cena salva ao iniciar."),
                                   QStringLiteral("nome"));
    parser.addOption(soundFontOption);
    parser.addOption(sceneOption);
    parser.addPositionalArgument(QStringLiteral("arquivos"),
                                 QStringLiteral("SoundFonts SF2/SF3 para carregar ao iniciar."),
                                 QStringLiteral("[arquivo.sf2 ...]"));
    parser.process(app);

    StudioController studio;
    QObject::connect(&app, &QCoreApplication::aboutToQuit, &studio, [&studio]() {
        studio.stopEngine();
    });
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("studio"), &studio);
    engine.load(QUrl(QStringLiteral("qrc:/FluidSynthStudio/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical() << "Falha ao carregar QML principal:"
                    << "qrc:/FluidSynthStudio/qml/Main.qml";
        return 1;
    }
    const QString soundFontPath = parser.value(soundFontOption);
    const QString sceneName = parser.value(sceneOption);
    const QStringList positionalFiles = parser.positionalArguments();
    if (!soundFontPath.isEmpty() || !sceneName.isEmpty() || !positionalFiles.isEmpty()) {
        QTimer::singleShot(0, &studio, [&studio, soundFontPath, sceneName, positionalFiles]() {
            if (!soundFontPath.isEmpty())
                studio.loadSoundFont(soundFontPath);
            for (const QString &path : positionalFiles)
                studio.loadSoundFont(path);
            if (!sceneName.isEmpty())
                studio.loadScene(sceneName);
        });
    } else {
        QTimer::singleShot(0, &studio, [&studio]() {
            studio.restoreLastSession();
        });
    }
    return app.exec();
}
