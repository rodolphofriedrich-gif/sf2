#include "app/StudioController.h"
#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QCoreApplication>
#include <QUrl>
int main(int argc,char *argv[]){
 QApplication app(argc,argv);
 QCoreApplication::setApplicationName("FluidSynth Studio Linux");
 QCoreApplication::setOrganizationName("SF Studio");
 StudioController studio;
 QQmlApplicationEngine engine;
 engine.rootContext()->setContextProperty("studio",&studio);
 engine.load(QUrl(QStringLiteral("qrc:/qt/qml/FluidSynthStudio/qml/Main.qml")));
 if(engine.rootObjects().isEmpty()) return 1;
 return app.exec();
}