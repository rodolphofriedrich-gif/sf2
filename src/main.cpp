#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QCoreApplication>

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);

    QCoreApplication::setApplicationName("FluidSynth Studio Linux");
    QCoreApplication::setOrganizationName("SF Studio");

    QQmlApplicationEngine engine;
    engine.loadFromModule("FluidSynthStudio", "Main");

    if (engine.rootObjects().isEmpty()) {
        return 1;
    }

    return app.exec();
}
