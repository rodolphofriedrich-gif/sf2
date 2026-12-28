#include "StudioController.h"

#include <QApplication>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QThread>
#include <QTimer>

#include <algorithm>
#include <cmath>
#include <iterator>

Q_LOGGING_CATEGORY(lcStudioSynth, "fluidsynthstudio.synth")
Q_LOGGING_CATEGORY(lcStudioMidi, "fluidsynthstudio.midi")
Q_LOGGING_CATEGORY(lcStudioScenes, "fluidsynthstudio.scenes")

namespace {
constexpr int MidiNoteOff = 0x80;
constexpr int MidiNoteOn = 0x90;
constexpr int MidiControlChange = 0xB0;
constexpr int MidiPitchBend = 0xE0;
constexpr int MidiKeyPressure = 0xA0;
constexpr int MidiChannelPressure = 0xD0;
constexpr int TracksChangedIntervalMs = 16;
constexpr int ReverbTrimNeutral = 64;
}

StudioController::StudioController(QObject *parent)
    : QObject(parent)
{
    connect(this, &StudioController::midiEventReceived, this,
            [this](int type, int channel, int data1, int data2) {
                switch (type) {
                case MidiNoteOn: noteOn(channel, data1, data2); break;
                case MidiNoteOff: noteOff(channel, data1); break;
                case MidiControlChange: controlChange(channel, data1, data2); break;
                case MidiPitchBend: pitchBend(channel, data1); break;
                case MidiChannelPressure: channelPressure(channel, data1); break;
                case MidiKeyPressure: keyPressure(channel, data1, data2); break;
                default: break; // Program Change não substitui as camadas escolhidas no mixer.
                }
            }, Qt::QueuedConnection);

    m_tracksChangedTimer = new QTimer(this);
    m_tracksChangedTimer->setSingleShot(true);
    m_tracksChangedTimer->setInterval(TracksChangedIntervalMs);

    m_audioMeterTimer = new QTimer(this);
    m_audioMeterTimer->setInterval(50);
    connect(m_audioMeterTimer, &QTimer::timeout, this,
            [this]() { emit audioFxChanged(); });
    connect(m_tracksChangedTimer, &QTimer::timeout,
            this, [this]() { emit tracksChanged(); });

    for (int i = 0; i < InitialTrackCount; ++i) {
        Track track;
        track.id = m_nextTrackId++;
        track.name = QStringLiteral("Faixa %1").arg(i + 1);
        track.midiChannel = i;
        track.volume = 0.8;
        track.pan = 0.5;
        track.reverbSend = 40;
        track.chorusSend = 0;
        m_tracks.append(track);
    }
}

StudioController::~StudioController()
{
    stopEngine();
}

void StudioController::scheduleTracksChanged()
{
    if (m_tracksChangedTimer && !m_tracksChangedTimer->isActive())
        m_tracksChangedTimer->start();
}

























void StudioController::setStatus(const QString &message)
{
    if (m_status == message)
        return;
    m_status = message;
    emit statusChanged();
}



void StudioController::reportError(const QString &title, const QString &message)
{
    emit errorOccurred(title.isEmpty() ? QStringLiteral("FluidSynth Studio") : title, message);
    setStatus(message);
}






































































































































