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
constexpr int SessionSaveDebounceMs = 450;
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

    m_sessionSaveTimer = new QTimer(this);
    m_sessionSaveTimer->setSingleShot(true);
    m_sessionSaveTimer->setInterval(SessionSaveDebounceMs);
    connect(m_sessionSaveTimer, &QTimer::timeout, this, &StudioController::saveLastSession);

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
    scheduleSessionSave();
}

void StudioController::scheduleSessionSave()
{
    // Não gravar estado parcial durante a restauração nem substituir uma sessão
    // válida por uma lista vazia quando o motor estiver desligado.
    if (m_restoringSession || !m_synth || !m_sessionSaveTimer)
        return;
    m_sessionSaveTimer->start();
}

QString StudioController::lastSessionFilePath() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
           + QStringLiteral("/last-session.json");
}

QJsonObject StudioController::captureLastSession() const
{
    QJsonObject session;
    session.insert(QStringLiteral("formatVersion"), 1);
    session.insert(QStringLiteral("scene"), captureScene());

    QJsonArray soundFonts;
    for (int i = 0; i < m_soundFonts.size() && i < m_soundFontPaths.size(); ++i) {
        QJsonObject item;
        item.insert(QStringLiteral("name"), m_soundFonts.at(i));
        item.insert(QStringLiteral("path"), m_soundFontPaths.at(i));
        soundFonts.append(item);
    }
    session.insert(QStringLiteral("soundFonts"), soundFonts);

    QJsonArray midiRoutes;
    for (const QVariant &deviceValue : m_midiDevices) {
        const QVariantMap device = deviceValue.toMap();
        QJsonObject route;
        route.insert(QStringLiteral("id"), device.value(QStringLiteral("id")).toString());
        route.insert(QStringLiteral("name"), device.value(QStringLiteral("name")).toString());
        route.insert(QStringLiteral("channel"), device.value(QStringLiteral("channel"), -1).toInt());
        route.insert(QStringLiteral("connected"), device.value(QStringLiteral("connected"), false).toBool());
        midiRoutes.append(route);
    }
    session.insert(QStringLiteral("midiRoutes"), midiRoutes);

    QJsonObject ui;
    ui.insert(QStringLiteral("activeModule"), m_lastInspectorModule);
    ui.insert(QStringLiteral("selectedTrack"), m_lastSelectedTrackIndex);
    ui.insert(QStringLiteral("selectedLayer"), m_lastSelectedLayerIndex);
    session.insert(QStringLiteral("ui"), ui);
    return session;
}

void StudioController::saveLastSession()
{
    if (m_restoringSession || !m_synth)
        return;

    const QJsonObject session = captureLastSession();
    const QString path = lastSessionFilePath();
    const QFileInfo info(path);
    if (!QDir().mkpath(info.absolutePath())) {
        qCWarning(lcStudioScenes) << "Não foi possível criar a pasta da última sessão:" << info.absolutePath();
        return;
    }

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        qCWarning(lcStudioScenes) << "Não foi possível salvar a última sessão:" << file.errorString();
        return;
    }
    const QByteArray payload = QJsonDocument(session).toJson(QJsonDocument::Indented);
    if (file.write(payload) != payload.size() || !file.commit()) {
        qCWarning(lcStudioScenes) << "Falha ao gravar a última sessão:" << file.errorString();
        return;
    }

    m_pendingSessionDocument = session;
    m_hasPendingSession = true;
    qCInfo(lcStudioScenes) << "Última sessão salva automaticamente em" << path;
}

void StudioController::restoreSessionDocument(const QJsonObject &session)
{
    const QJsonObject scene = session.value(QStringLiteral("scene")).toObject();
    QString validationError;
    if (!validateSceneObject(scene, &validationError)) {
        reportError(QStringLiteral("Última sessão inválida"), validationError);
        m_hasPendingSession = false;
        return;
    }

    m_restoringSession = true;

    const QJsonArray soundFonts = session.value(QStringLiteral("soundFonts")).toArray();
    for (const QJsonValue &value : soundFonts) {
        const QString path = value.toObject().value(QStringLiteral("path")).toString();
        if (!path.isEmpty() && QFileInfo::exists(path))
            loadSoundFont(path);
        else if (!path.isEmpty())
            qCWarning(lcStudioSynth) << "SoundFont salvo não encontrado:" << path;
    }

    applyScene(scene);

    const QJsonObject ui = session.value(QStringLiteral("ui")).toObject();
    const QString module = ui.value(QStringLiteral("activeModule")).toString();
    const QStringList validModules = {
        QStringLiteral("Instrumento & Timbre"),
        QStringLiteral("Envelope · Amp ADSR"),
        QStringLiteral("Filtro · Low-Pass / Modulação"),
        QStringLiteral("LFO · Vibrato"),
        QStringLiteral("Efeitos & Envios · FX Rack"),
        QStringLiteral("Master DSP · Processamento"),
        QStringLiteral("Cenas / Snapshots"),
        QStringLiteral("SoundFonts & Presets"),
        QStringLiteral("Áudio, MIDI & Roteamento"),
        QStringLiteral("Configurações do Estúdio")
    };
    m_lastInspectorModule = validModules.contains(module)
                                ? module : QStringLiteral("Instrumento & Timbre");
    m_lastSelectedTrackIndex = std::clamp(
        ui.value(QStringLiteral("selectedTrack")).toInt(0),
        0, std::max(0, static_cast<int>(m_tracks.size()) - 1));
    const int layerCount = m_tracks.isEmpty()
                               ? 0 : m_tracks.at(m_lastSelectedTrackIndex).layers.size();
    m_lastSelectedLayerIndex = layerCount > 0
                                   ? std::clamp(ui.value(QStringLiteral("selectedLayer")).toInt(0),
                                                0, layerCount - 1)
                                   : 0;
    emit sessionUiStateChanged();

    // Os IDs ALSA podem mudar entre inicializações. Priorizar o nome da porta
    // e usar o ID antigo apenas como alternativa.
    for (const QJsonValue &value : session.value(QStringLiteral("midiRoutes")).toArray()) {
        const QJsonObject saved = value.toObject();
        const QString savedName = saved.value(QStringLiteral("name")).toString();
        QString deviceId;
        if (!savedName.isEmpty()) {
            for (const QVariant &deviceValue : m_midiDevices) {
                const QVariantMap device = deviceValue.toMap();
                if (device.value(QStringLiteral("name")).toString() == savedName) {
                    deviceId = device.value(QStringLiteral("id")).toString();
                    break;
                }
            }
        } else {
            deviceId = saved.value(QStringLiteral("id")).toString();
        }
        if (!deviceId.isEmpty() && m_midiChannelMap.contains(deviceId)) {
            setMidiDeviceChannel(deviceId, saved.value(QStringLiteral("channel")).toInt(-1));
            if (saved.value(QStringLiteral("connected")).toBool(false))
                connectMidiDevice(deviceId);
        }
    }

    m_restoringSession = false;
    m_hasPendingSession = false;
    setStatus(QStringLiteral("Última sessão restaurada automaticamente"));
}

bool StudioController::restoreLastSession()
{
    QFile file(lastSessionFilePath());
    if (!file.exists())
        return false;
    if (!file.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Falha ao restaurar a sessão"), file.errorString());
        return false;
    }
    if (file.size() > 8 * 1024 * 1024) {
        reportError(QStringLiteral("Última sessão inválida"),
                    QStringLiteral("O arquivo de sessão excede o limite de 8 MB."));
        return false;
    }

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject() ||
        document.object().value(QStringLiteral("formatVersion")).toInt() != 1) {
        reportError(QStringLiteral("Última sessão inválida"),
                    error.error == QJsonParseError::NoError
                        ? QStringLiteral("Formato de sessão não reconhecido.")
                        : error.errorString());
        return false;
    }

    m_pendingSessionDocument = document.object();
    m_hasPendingSession = true;
    startEngine();
    return m_synth != nullptr;
}

void StudioController::saveUiState(const QString &module, int trackIndex, int layerIndex)
{
    if (m_restoringSession)
        return;
    if (!module.isEmpty())
        m_lastInspectorModule = module;
    m_lastSelectedTrackIndex = std::max(0, trackIndex);
    m_lastSelectedLayerIndex = std::max(0, layerIndex);
    emit sessionUiStateChanged();
    scheduleSessionSave();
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
