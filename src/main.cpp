#include "app/StudioController.h"
#include <QApplication>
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
    QCoreApplication::setApplicationVersion(QStringLiteral("0.2.0"));

    StudioController studio;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("studio"), &studio);
    engine.load(QUrl(QStringLiteral("qrc:/FluidSynthStudio/qml/Main.qml")));
    if (engine.rootObjects().isEmpty()) {
        qCritical() << "Falha ao carregar QML principal:"
                    << "qrc:/FluidSynthStudio/qml/Main.qml";
        return 1;
    }
    return app.exec();
}
