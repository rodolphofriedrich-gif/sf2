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


Q_DECLARE_LOGGING_CATEGORY(lcStudioMidi)
namespace {
constexpr int MidiNoteOff = 0x80;
constexpr int MidiNoteOn = 0x90;
constexpr int MidiControlChange = 0xB0;
constexpr int MidiPitchBend = 0xE0;
constexpr int MidiKeyPressure = 0xA0;
constexpr int MidiChannelPressure = 0xD0;
}

void StudioController::recordMidiEvent(int type, int channel, int data1, int data2)
{
    QString description;
    switch (type) {
    case MidiNoteOn: description = QStringLiteral("Nota %1 · Vel. %2").arg(data1).arg(data2); break;
    case MidiNoteOff: description = QStringLiteral("Nota %1 · Off").arg(data1); break;
    case MidiControlChange: description = QStringLiteral("CC %1 = %2").arg(data1).arg(data2); break;
    case MidiPitchBend: description = QStringLiteral("Pitch Bend = %1").arg(data1 - 8192); break;
    case MidiChannelPressure: description = QStringLiteral("Aftertouch = %1").arg(data1); break;
    case MidiKeyPressure: description = QStringLiteral("Aftertouch nota %1 = %2").arg(data1).arg(data2); break;
    default: return;
    }

    QVariantMap item;
    item.insert(QStringLiteral("time"), QDateTime::currentDateTime().toString(QStringLiteral("HH:mm:ss.zzz")));
    item.insert(QStringLiteral("channel"), channel + 1);
    item.insert(QStringLiteral("text"), description);
    m_recentMidiEvents.prepend(item);
    while (m_recentMidiEvents.size() > 10)
        m_recentMidiEvents.removeLast();
    emit recentMidiEventsChanged();
}

bool StudioController::openMidiInput()
{
    if (m_alsaSeq)
        return true;

    const int openResult = snd_seq_open(&m_alsaSeq, "default",
                                        SND_SEQ_OPEN_INPUT, SND_SEQ_NONBLOCK);
    if (openResult < 0) {
        qCWarning(lcStudioMidi) << "Não foi possível abrir ALSA Sequencer:" << snd_strerror(openResult);
        m_alsaSeq = nullptr;
        setStatus(QString("Entrada MIDI ALSA indisponível: %1")
                      .arg(QString::fromLocal8Bit(snd_strerror(openResult))));
        return false;
    }

    snd_seq_set_client_name(m_alsaSeq, "FluidSynth Studio Linux");
    m_alsaPort = snd_seq_create_simple_port(
        m_alsaSeq, "MIDI Input",
        SND_SEQ_PORT_CAP_WRITE | SND_SEQ_PORT_CAP_SUBS_WRITE,
        SND_SEQ_PORT_TYPE_MIDI_GENERIC | SND_SEQ_PORT_TYPE_APPLICATION);
    if (m_alsaPort < 0) {
        setStatus(QString("Não foi possível criar a porta MIDI: %1")
                      .arg(QString::fromLocal8Bit(snd_strerror(m_alsaPort))));
        snd_seq_close(m_alsaSeq);
        m_alsaSeq = nullptr;
        return false;
    }

    snd_seq_nonblock(m_alsaSeq, 1);
    snd_seq_connect_from(m_alsaSeq, m_alsaPort,
                         SND_SEQ_CLIENT_SYSTEM, SND_SEQ_PORT_SYSTEM_ANNOUNCE);
    if (!m_midiPollTimer) {
        m_midiPollTimer = new QTimer(this);
        m_midiPollTimer->setInterval(4);
        connect(m_midiPollTimer, &QTimer::timeout,
                this, &StudioController::pollMidiInput);
    }
    m_midiPollTimer->start();
    refreshMidiDevices();
    qCInfo(lcStudioMidi) << "Entrada ALSA Sequencer inicializada";
    return true;
}

void StudioController::closeMidiInput()
{
    if (m_midiPollTimer)
        m_midiPollTimer->stop();

    if (m_alsaSeq) {
        for (const QString &source : m_connectedMidiSources) {
            const QStringList parts = source.split(':');
            if (parts.size() == 2)
                snd_seq_disconnect_from(m_alsaSeq, m_alsaPort,
                                        parts.at(0).toInt(), parts.at(1).toInt());
        }
        m_connectedMidiSources.clear();
        snd_seq_close(m_alsaSeq);
        m_alsaSeq = nullptr;
    }
    m_alsaPort = -1;
    m_midiDevices.clear();
    emit midiDevicesChanged();
}

void StudioController::refreshMidiDevices()
{
    if (!m_alsaSeq) {
        m_midiDevices.clear();
        emit midiDevicesChanged();
        return;
    }

    QVariantList devices;
    snd_seq_client_info_t *clientInfo = nullptr;
    snd_seq_port_info_t *portInfo = nullptr;
    snd_seq_client_info_alloca(&clientInfo);
    snd_seq_port_info_alloca(&portInfo);
    snd_seq_client_info_set_client(clientInfo, -1);

    QSet<QString> availableSources;
    const int ownClient = snd_seq_client_id(m_alsaSeq);
    while (snd_seq_query_next_client(m_alsaSeq, clientInfo) >= 0) {
        const int client = snd_seq_client_info_get_client(clientInfo);
        if (client == ownClient || client == SND_SEQ_CLIENT_SYSTEM)
            continue;

        const QString clientName = QString::fromLocal8Bit(
            snd_seq_client_info_get_name(clientInfo));
        snd_seq_port_info_set_client(portInfo, client);
        snd_seq_port_info_set_port(portInfo, -1);
        while (snd_seq_query_next_port(m_alsaSeq, portInfo) >= 0) {
            const unsigned int caps = snd_seq_port_info_get_capability(portInfo);
            if ((caps & SND_SEQ_PORT_CAP_READ) == 0 ||
                (caps & SND_SEQ_PORT_CAP_SUBS_READ) == 0)
                continue;

            const int port = snd_seq_port_info_get_port(portInfo);
            const QString id = QString("%1:%2").arg(client).arg(port);
            availableSources.insert(id);
            const QString portName = QString::fromLocal8Bit(
                snd_seq_port_info_get_name(portInfo));
            if (!m_midiChannelMap.contains(id))
                m_midiChannelMap.insert(id, -1);

            QVariantMap item;
            item.insert(QStringLiteral("id"), id);
            item.insert(QStringLiteral("name"), clientName + " · " + portName);
            item.insert(QStringLiteral("connected"), m_connectedMidiSources.contains(id));
            item.insert(QStringLiteral("channel"), m_midiChannelMap.value(id, -1));
            devices.append(item);
        }
    }

    m_midiDevices = devices;
    for (auto it = m_connectedMidiSources.begin(); it != m_connectedMidiSources.end();) {
        if (!availableSources.contains(*it))
            it = m_connectedMidiSources.erase(it);
        else
            ++it;
    }
    for (auto it = m_midiChannelMap.begin(); it != m_midiChannelMap.end();) {
        if (!availableSources.contains(it.key()))
            it = m_midiChannelMap.erase(it);
        else
            ++it;
    }
    emit midiDevicesChanged();
}

void StudioController::connectMidiDevice(const QString &deviceId)
{
    if (!m_alsaSeq || !m_synth) {
        setStatus("Ligue o motor antes de conectar um controlador MIDI");
        return;
    }
    if (m_connectedMidiSources.contains(deviceId))
        return;

    const QStringList parts = deviceId.split(':');
    if (parts.size() != 2) {
        setStatus("Identificação de dispositivo MIDI inválida");
        return;
    }

    const int client = parts.at(0).toInt();
    const int port = parts.at(1).toInt();
    const int result = snd_seq_connect_from(m_alsaSeq, m_alsaPort, client, port);
    if (result < 0) {
        setStatus(QString("Falha ao conectar controlador MIDI: %1")
                      .arg(QString::fromLocal8Bit(snd_strerror(result))));
        return;
    }

    m_connectedMidiSources.insert(deviceId);
    refreshMidiDevices();
    scheduleSessionSave();
    setStatus("Controlador MIDI conectado");
}

void StudioController::disconnectMidiDevice(const QString &deviceId)
{
    if (!m_alsaSeq || !m_connectedMidiSources.contains(deviceId))
        return;

    const QStringList parts = deviceId.split(':');
    if (parts.size() == 2) {
        const int result = snd_seq_disconnect_from(
            m_alsaSeq, m_alsaPort, parts.at(0).toInt(), parts.at(1).toInt());
        if (result < 0) {
            setStatus(QString("Falha ao desconectar controlador MIDI: %1")
                          .arg(QString::fromLocal8Bit(snd_strerror(result))));
            return;
        }
    }

    const int forcedChannel = m_midiChannelMap.value(deviceId, -1);
    for (int i = 0; i < m_tracks.size(); ++i) {
        if (forcedChannel < 0 || trackReceivesMidi(m_tracks.at(i), forcedChannel))
            silenceTrack(i);
    }
    m_connectedMidiSources.remove(deviceId);
    refreshMidiDevices();
    scheduleSessionSave();
    setStatus("Controlador MIDI desconectado");
}

void StudioController::setMidiDeviceChannel(const QString &deviceId, int channel)
{
    if (channel < -1 || channel > 15 || !m_midiChannelMap.contains(deviceId))
        return;

    const int oldChannel = m_midiChannelMap.value(deviceId, -1);
    if (oldChannel == channel)
        return;

    for (int i = 0; i < m_tracks.size(); ++i) {
        if (oldChannel < 0 || trackReceivesMidi(m_tracks.at(i), oldChannel) ||
            channel < 0 || trackReceivesMidi(m_tracks.at(i), channel))
            silenceTrack(i);
    }
    m_midiChannelMap.insert(deviceId, channel);
    refreshMidiDevices();
    scheduleSessionSave();
    setStatus(channel < 0
                  ? QStringLiteral("Controlador seguirá os canais MIDI enviados pelo dispositivo")
                  : QString("Controlador direcionado ao canal MIDI %1").arg(channel + 1));
}

void StudioController::resetMidiRouting()
{
    for (auto it = m_midiChannelMap.begin(); it != m_midiChannelMap.end(); ++it)
        it.value() = -1;
    for (QVariant &deviceValue : m_midiDevices) {
        QVariantMap device = deviceValue.toMap();
        device.insert(QStringLiteral("channel"), -1);
        deviceValue = device;
    }
    emit midiDevicesChanged();
    scheduleSessionSave();
    setStatus(QStringLiteral("Roteamento MIDI restaurado: todos os dispositivos seguem o canal recebido"));
}

void StudioController::pollMidiInput()
{
    if (!m_alsaSeq || !m_synth)
        return;

    snd_seq_event_t *event = nullptr;
    while (snd_seq_event_input(m_alsaSeq, &event) >= 0) {
        if (!event)
            continue;

        const bool topologyChanged = event->type == SND_SEQ_EVENT_CLIENT_START ||
                                     event->type == SND_SEQ_EVENT_CLIENT_EXIT ||
                                     event->type == SND_SEQ_EVENT_CLIENT_CHANGE ||
                                     event->type == SND_SEQ_EVENT_PORT_START ||
                                     event->type == SND_SEQ_EVENT_PORT_EXIT ||
                                     event->type == SND_SEQ_EVENT_PORT_CHANGE ||
                                     event->type == SND_SEQ_EVENT_PORT_SUBSCRIBED ||
                                     event->type == SND_SEQ_EVENT_PORT_UNSUBSCRIBED;
        if (topologyChanged) {
            if (event->type == SND_SEQ_EVENT_PORT_EXIT ||
                event->type == SND_SEQ_EVENT_CLIENT_EXIT) {
                const int removedClient = event->data.addr.client;
                const int removedPort = event->data.addr.port;
                const QString exactSource = QString("%1:%2").arg(removedClient).arg(removedPort);
                const QString clientPrefix = QString("%1:").arg(removedClient);
                QStringList removedSources;
                for (const QString &source : m_connectedMidiSources) {
                    if ((event->type == SND_SEQ_EVENT_PORT_EXIT && source == exactSource) ||
                        (event->type == SND_SEQ_EVENT_CLIENT_EXIT && source.startsWith(clientPrefix))) {
                        const int forcedChannel = m_midiChannelMap.value(source, -1);
                        for (int i = 0; i < m_tracks.size(); ++i) {
                            if (forcedChannel < 0 || trackReceivesMidi(m_tracks.at(i), forcedChannel))
                                silenceTrack(i);
                        }
                        removedSources.append(source);
                    }
                }
                for (const QString &source : removedSources) {
                    m_connectedMidiSources.remove(source);
                    m_midiChannelMap.remove(source);
                }
            }
            QTimer::singleShot(100, this, [this]() { refreshMidiDevices(); });
            snd_seq_free_event(event);
            continue;
        }

        const QString sourceId = QString("%1:%2")
                                     .arg(event->source.client)
                                     .arg(event->source.port);
        if (!m_connectedMidiSources.contains(sourceId)) {
            snd_seq_free_event(event);
            continue;
        }

        const int forcedChannel = m_midiChannelMap.value(sourceId, -1);
        switch (event->type) {
        case SND_SEQ_EVENT_NOTEON: {
            const int sourceChannel = event->data.note.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            const int type = event->data.note.velocity == 0 ? MidiNoteOff : MidiNoteOn;
            recordMidiEvent(type, channel, event->data.note.note, event->data.note.velocity);
            emit midiEventReceived(type, channel, event->data.note.note, event->data.note.velocity);
            break;
        }
        case SND_SEQ_EVENT_NOTEOFF: {
            const int sourceChannel = event->data.note.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            recordMidiEvent(MidiNoteOff, channel, event->data.note.note, 0);
            emit midiEventReceived(MidiNoteOff, channel, event->data.note.note, 0);
            break;
        }
        case SND_SEQ_EVENT_CONTROLLER: {
            const int sourceChannel = event->data.control.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            recordMidiEvent(MidiControlChange, channel, event->data.control.param,
                            event->data.control.value);
            emit midiEventReceived(MidiControlChange, channel,
                                   event->data.control.param, event->data.control.value);
            break;
        }
        case SND_SEQ_EVENT_PITCHBEND: {
            const int sourceChannel = event->data.control.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            recordMidiEvent(MidiPitchBend, channel, event->data.control.value + 8192, 0);
            emit midiEventReceived(MidiPitchBend, channel,
                                   event->data.control.value + 8192, 0);
            break;
        }
        case SND_SEQ_EVENT_CHANPRESS: {
            const int sourceChannel = event->data.control.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            recordMidiEvent(MidiChannelPressure, channel, event->data.control.value, 0);
            emit midiEventReceived(MidiChannelPressure, channel, event->data.control.value, 0);
            break;
        }
        case SND_SEQ_EVENT_KEYPRESS: {
            const int sourceChannel = event->data.note.channel;
            const int channel = forcedChannel >= 0 ? forcedChannel : sourceChannel;
            recordMidiEvent(MidiKeyPressure, channel, event->data.note.note,
                            event->data.note.velocity);
            emit midiEventReceived(MidiKeyPressure, channel, event->data.note.note,
                                   event->data.note.velocity);
            break;
        }
        default:
            break;
        }
        snd_seq_free_event(event);
    }
}

void StudioController::channelPressure(int midiChannel, int value)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 || value < 0 || value > 127)
        return;

    for (const Track &track : m_tracks) {
        if (!trackReceivesMidi(track, midiChannel))
            continue;
        for (const InstrumentLayer &layer : track.layers)
            fluid_synth_channel_pressure(m_synth, layer.synthChannel, value);
    }
}

void StudioController::keyPressure(int midiChannel, int key, int value)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 ||
        key < 0 || key > 127 || value < 0 || value > 127)
        return;

    for (const Track &track : m_tracks) {
        if (!trackReceivesMidi(track, midiChannel))
            continue;
        for (const InstrumentLayer &layer : track.layers) {
            if (key >= layer.lowKey && key <= layer.highKey)
                fluid_synth_key_pressure(m_synth, layer.synthChannel, key, value);
        }
    }
}

void StudioController::noteOn(int midiChannel, int key, int velocity)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 || key < 0 || key > 127)
        return;

    const int safeVelocity = std::clamp(velocity, 0, 127);
    if (safeVelocity == 0) {
        noteOff(midiChannel, key);
        return;
    }

    for (int trackIndex = 0; trackIndex < m_tracks.size(); ++trackIndex) {
        const Track &track = m_tracks.at(trackIndex);
        if (!trackReceivesMidi(track, midiChannel) || !trackIsAudible(trackIndex))
            continue;
        for (int layerIndex = 0; layerIndex < track.layers.size(); ++layerIndex) {
            const InstrumentLayer &layer = track.layers.at(layerIndex);
            if (key < layer.lowKey || key > layer.highKey ||
                !layerIsAudible(trackIndex, layerIndex))
                continue;
            fluid_synth_noteon(m_synth, layer.synthChannel, key, safeVelocity);
        }
    }
}

void StudioController::noteOff(int midiChannel, int key)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 || key < 0 || key > 127)
        return;

    // Nota-off é enviada mesmo a layers mutados/soloados para libertar notas já iniciadas.
    for (const Track &track : m_tracks) {
        if (!trackReceivesMidi(track, midiChannel))
            continue;
        for (const InstrumentLayer &layer : track.layers) {
            if (key >= layer.lowKey && key <= layer.highKey)
                fluid_synth_noteoff(m_synth, layer.synthChannel, key);
        }
    }
}

void StudioController::controlChange(int midiChannel, int controller, int value)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 ||
        controller < 0 || controller > 127 || value < 0 || value > 127)
        return;

    for (int i = 0; i < m_tracks.size(); ++i) {
        if (!trackReceivesMidi(m_tracks.at(i), midiChannel))
            continue;

        if (controller == 7) {
            setTrackVolume(i, value / 127.0);
            continue;
        }
        if (controller == 10) {
            setTrackPan(i, value / 127.0);
            continue;
        }
        if (controller == 91) {
            setTrackReverbSend(i, value);
            continue;
        }
        if (controller == 93) {
            setTrackChorusSend(i, value);
            continue;
        }
        for (const InstrumentLayer &layer : m_tracks.at(i).layers)
            fluid_synth_cc(m_synth, layer.synthChannel, controller, value);
    }
}

void StudioController::pitchBend(int midiChannel, int value)
{
    if (!m_synth || midiChannel < 0 || midiChannel > 15 || value < 0 || value > 16383)
        return;

    for (const Track &track : m_tracks) {
        if (!trackReceivesMidi(track, midiChannel))
            continue;
        for (const InstrumentLayer &layer : track.layers)
            fluid_synth_pitch_bend(m_synth, layer.synthChannel, value);
    }
}

void StudioController::panic()
{
    if (!m_synth) {
        setStatus(QStringLiteral("O motor está desligado"));
        return;
    }
    for (const Track &track : m_tracks) {
        for (const InstrumentLayer &layer : track.layers) {
            fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
            fluid_synth_cc(m_synth, layer.synthChannel, 120, 0);
            fluid_synth_cc(m_synth, layer.synthChannel, 123, 0);
        }
    }
    setStatus(QStringLiteral("Pânico MIDI: todas as notas interrompidas"));
}
