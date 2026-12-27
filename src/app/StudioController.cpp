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

bool StudioController::validTrackIndex(int trackIndex) const
{
    return trackIndex >= 0 && trackIndex < m_tracks.size();
}

bool StudioController::validLayerIndex(int trackIndex, int layerIndex) const
{
    return validTrackIndex(trackIndex) &&
           layerIndex >= 0 && layerIndex < m_tracks.at(trackIndex).layers.size();
}

QString StudioController::uniqueTrackName(const QString &baseName, int ignoreTrackIndex) const
{
    const QString cleanBase = baseName.trimmed().left(32);
    auto isTaken = [this, ignoreTrackIndex](const QString &candidate) {
        for (int i = 0; i < m_tracks.size(); ++i) {
            if (i == ignoreTrackIndex)
                continue;
            if (m_tracks.at(i).name.compare(candidate, Qt::CaseInsensitive) == 0)
                return true;
        }
        return false;
    };

    if (!isTaken(cleanBase))
        return cleanBase;

    for (int suffix = 2; suffix < 100000; ++suffix) {
        const QString ending = QStringLiteral(" %1").arg(suffix);
        const QString candidate = cleanBase.left(std::max(1, 32 - static_cast<int>(ending.size()))) + ending;
        if (!isTaken(candidate))
            return candidate;
    }
    return QStringLiteral("Faixa %1").arg(m_nextTrackId);
}

bool StudioController::trackReceivesMidi(const Track &track, int midiChannel) const
{
    return midiChannel >= 0 && midiChannel <= 15 &&
           (track.midiChannel == -1 || track.midiChannel == midiChannel);
}

bool StudioController::trackIsAudible(int trackIndex) const
{
    if (!validTrackIndex(trackIndex))
        return false;
    const Track &track = m_tracks.at(trackIndex);
    if (track.muted)
        return false;
    const bool anyTrackSolo = std::any_of(
        m_tracks.cbegin(), m_tracks.cend(),
        [](const Track &item) { return item.solo; });
    return !anyTrackSolo || track.solo;
}

bool StudioController::layerIsAudible(int trackIndex, int layerIndex) const
{
    if (!validLayerIndex(trackIndex, layerIndex) || !trackIsAudible(trackIndex))
        return false;
    const Track &track = m_tracks.at(trackIndex);
    const InstrumentLayer &layer = track.layers.at(layerIndex);
    if (layer.muted)
        return false;
    const bool anyLayerSolo = std::any_of(
        track.layers.cbegin(), track.layers.cend(),
        [](const InstrumentLayer &item) { return item.solo; });
    return !anyLayerSolo || layer.solo;
}

void StudioController::applyTrackMix(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;

    // Notifica também com o motor desligado: os controles de faixa continuam editáveis.
    scheduleTracksChanged();
    if (!m_synth)
        return;

    Track &track = m_tracks[trackIndex];
    for (int layerIndex = 0; layerIndex < track.layers.size(); ++layerIndex) {
        const InstrumentLayer &layer = track.layers.at(layerIndex);
        const double gain = layerIsAudible(trackIndex, layerIndex)
                                ? std::clamp(track.volume * layer.volume, 0.0, 1.0)
                                : 0.0;
        const int midiVolume = static_cast<int>(std::lround(gain * 127.0));
        const double combinedPan = std::clamp(track.pan + (layer.pan - 0.5), 0.0, 1.0);
        const int midiPan = static_cast<int>(std::lround(combinedPan * 127.0));
        const int reverb = std::clamp(track.reverbSend + (layer.reverbSend - ReverbTrimNeutral), 0, 127);
        const int chorus = std::clamp(track.chorusSend + layer.chorusSend, 0, 127);

        fluid_synth_cc(m_synth, layer.synthChannel, 7, midiVolume);
        fluid_synth_cc(m_synth, layer.synthChannel, 10, midiPan);
        fluid_synth_cc(m_synth, layer.synthChannel, 91, reverb);
        fluid_synth_cc(m_synth, layer.synthChannel, 93, chorus);
        applyLayerSynthesis(layer);
    }
}

void StudioController::applyLayerSynthesis(const InstrumentLayer &layer)
{
    if (!m_synth || layer.synthChannel < 0)
        return;

    const auto timecentsForScale = [](double scale) {
        return static_cast<float>(1200.0 * std::log2(std::clamp(scale, 0.125, 8.0)));
    };
    const auto setGenerator = [this, &layer](int generator, double offset) {
        if (fluid_synth_set_gen(m_synth, layer.synthChannel, generator,
                                static_cast<float>(offset)) != FLUID_OK) {
            qCWarning(lcStudioSynth) << "Falha ao aplicar gerador SF2"
                                     << generator << "na camada" << layer.synthChannel;
        }
    };

    // Tempo do envelope: escala multiplicativa em relação ao envelope nativo do SoundFont.
    setGenerator(GEN_VOLENVATTACK, timecentsForScale(layer.ampAttackScale));
    setGenerator(GEN_VOLENVDECAY, timecentsForScale(layer.ampDecayScale));
    setGenerator(GEN_VOLENVSUSTAIN, std::clamp(layer.ampSustainDb, 0.0, 48.0) * 10.0);
    setGenerator(GEN_VOLENVRELEASE, timecentsForScale(layer.ampReleaseScale));

    // Envelope de modulação aplicado ao envelope do filtro SoundFont.
    setGenerator(GEN_MODENVATTACK, timecentsForScale(layer.filterAttackScale));
    setGenerator(GEN_MODENVDECAY, timecentsForScale(layer.filterDecayScale));
    setGenerator(GEN_MODENVSUSTAIN,
                 (100.0 - std::clamp(layer.filterSustainPercent, 0.0, 100.0)) * 10.0);
    setGenerator(GEN_MODENVRELEASE, timecentsForScale(layer.filterReleaseScale));

    // Filtro low-pass SF2. 20 kHz é a referência aproximada de abertura máxima.
    const double cutoffOffset = std::clamp(1200.0 * std::log2(
        std::clamp(layer.filterCutoffHz, 20.0, 20000.0) / 20000.0), -12000.0, 0.0);
    setGenerator(GEN_FILTERFC, cutoffOffset);
    setGenerator(GEN_FILTERQ, std::clamp(layer.filterResonanceCb, 0.0, 960.0));
    setGenerator(GEN_MODENVTOFILTERFC,
                 std::clamp(layer.filterEnvAmountCents, -12000.0, 12000.0));

    // Vibrato via LFO de modulação do SoundFont.
    setGenerator(GEN_VIBLFOFREQ, timecentsForScale(layer.vibratoRateScale));
    setGenerator(GEN_VIBLFOTOPITCH, std::clamp(layer.vibratoDepthCents, 0.0, 1200.0));
    setGenerator(GEN_COARSETUNE, std::clamp(layer.transposeSemitones, -24.0, 24.0));
    setGenerator(GEN_FINETUNE, std::clamp(layer.fineTuneCents, -100.0, 100.0));
}

void StudioController::applyAllTrackMix()
{
    for (int i = 0; i < m_tracks.size(); ++i)
        applyTrackMix(i);
    scheduleTracksChanged();
}

void StudioController::silenceTrack(int trackIndex)
{
    if (!m_synth || !validTrackIndex(trackIndex))
        return;
    for (const auto &layer : m_tracks.at(trackIndex).layers)
        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
}

QVariantList StudioController::tracks() const
{
    QVariantList result;
    result.reserve(m_tracks.size());

    for (const Track &track : m_tracks) {
        QVariantMap item;
        item.insert(QStringLiteral("id"), track.id);
        item.insert(QStringLiteral("name"), track.name);
        item.insert(QStringLiteral("midiChannel"), track.midiChannel);
        item.insert(QStringLiteral("volume"), track.volume);
        item.insert(QStringLiteral("pan"), track.pan);
        item.insert(QStringLiteral("muted"), track.muted);
        item.insert(QStringLiteral("solo"), track.solo);
        item.insert(QStringLiteral("reverbSend"), track.reverbSend);
        item.insert(QStringLiteral("chorusSend"), track.chorusSend);
        item.insert(QStringLiteral("layerCount"), track.layers.size());

        QVariantList layers;
        for (const InstrumentLayer &layer : track.layers) {
            QVariantMap layerItem;
            layerItem.insert(QStringLiteral("soundFont"), layer.soundFontName);
            layerItem.insert(QStringLiteral("soundFontPath"), layer.soundFontPath);
            layerItem.insert(QStringLiteral("preset"), layer.presetName);
            layerItem.insert(QStringLiteral("bank"), layer.bank);
            layerItem.insert(QStringLiteral("program"), layer.program);
            layerItem.insert(QStringLiteral("volume"), layer.volume);
            layerItem.insert(QStringLiteral("pan"), layer.pan);
            layerItem.insert(QStringLiteral("muted"), layer.muted);
            layerItem.insert(QStringLiteral("solo"), layer.solo);
            layerItem.insert(QStringLiteral("lowKey"), layer.lowKey);
            layerItem.insert(QStringLiteral("highKey"), layer.highKey);
            layerItem.insert(QStringLiteral("reverbSend"), layer.reverbSend);
            layerItem.insert(QStringLiteral("chorusSend"), layer.chorusSend);
            layerItem.insert(QStringLiteral("ampAttackScale"), layer.ampAttackScale);
            layerItem.insert(QStringLiteral("ampDecayScale"), layer.ampDecayScale);
            layerItem.insert(QStringLiteral("ampSustainDb"), layer.ampSustainDb);
            layerItem.insert(QStringLiteral("ampReleaseScale"), layer.ampReleaseScale);
            layerItem.insert(QStringLiteral("filterAttackScale"), layer.filterAttackScale);
            layerItem.insert(QStringLiteral("filterDecayScale"), layer.filterDecayScale);
            layerItem.insert(QStringLiteral("filterSustainPercent"), layer.filterSustainPercent);
            layerItem.insert(QStringLiteral("filterReleaseScale"), layer.filterReleaseScale);
            layerItem.insert(QStringLiteral("filterCutoffHz"), layer.filterCutoffHz);
            layerItem.insert(QStringLiteral("filterResonanceCb"), layer.filterResonanceCb);
            layerItem.insert(QStringLiteral("filterEnvAmountCents"), layer.filterEnvAmountCents);
            layerItem.insert(QStringLiteral("vibratoRateScale"), layer.vibratoRateScale);
            layerItem.insert(QStringLiteral("vibratoDepthCents"), layer.vibratoDepthCents);
            layerItem.insert(QStringLiteral("transposeSemitones"), layer.transposeSemitones);
            layerItem.insert(QStringLiteral("fineTuneCents"), layer.fineTuneCents);
            layers.append(layerItem);
        }
        item.insert(QStringLiteral("layers"), layers);
        result.append(item);
    }
    return result;
}

int StudioController::allocateSynthChannel() const
{
    if (!m_synth)
        return -1;

    for (int candidate = 16; candidate < 256; ++candidate) {
        bool used = false;
        for (const Track &track : m_tracks) {
            for (const InstrumentLayer &layer : track.layers) {
                if (layer.synthChannel == candidate) {
                    used = true;
                    break;
                }
            }
            if (used)
                break;
        }
        if (!used)
            return candidate;
    }
    return -1;
}

void StudioController::setStatus(const QString &message)
{
    if (m_status == message)
        return;
    m_status = message;
    emit statusChanged();
}

bool StudioController::isValidSceneName(const QString &name)
{
    static const QRegularExpression safeName(QStringLiteral("^[A-Za-z0-9 _-]{1,64}$"));
    return name == name.trimmed() && safeName.match(name).hasMatch();
}

void StudioController::reportError(const QString &title, const QString &message)
{
    emit errorOccurred(title.isEmpty() ? QStringLiteral("FluidSynth Studio") : title, message);
    setStatus(message);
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
    setStatus(channel < 0
                  ? QStringLiteral("Controlador seguirá os canais MIDI enviados pelo dispositivo")
                  : QString("Controlador direcionado ao canal MIDI %1").arg(channel + 1));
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

void StudioController::startEngine()
{
    if (m_synth) {
        setStatus("Motor já está ativo");
        return;
    }

    m_settings = new_fluid_settings();
    if (!m_settings) {
        reportError(QStringLiteral("Falha ao iniciar o motor"),
                    QStringLiteral("Não foi possível criar as configurações do FluidSynth."));
        return;
    }

    fluid_settings_setnum(m_settings, "synth.sample-rate", 44100.0);
    fluid_settings_setint(m_settings, "synth.polyphony", 512);
    fluid_settings_setint(m_settings, "synth.midi-channels", 256);
    fluid_settings_setnum(m_settings, "synth.gain", m_masterVolume);

    m_synth = new_fluid_synth(m_settings);
    if (!m_synth) {
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        reportError(QStringLiteral("Falha ao iniciar o motor"),
                    QStringLiteral("Não foi possível criar a instância do sintetizador."));
        emit engineRunningChanged();
        return;
    }

    m_audioFx.setSynth(m_synth);
    m_audioFx.reset();

    // Toda a configuração do sintetizador e do mixer ocorre antes de iniciar
    // a thread de áudio do driver, evitando alterações concorrentes no arranque.
    fluid_synth_reverb_on(m_synth, -1, m_reverb ? 1 : 0);
    fluid_synth_chorus_on(m_synth, -1, m_chorus ? 1 : 0);
    applyEffectParameters();
    applyAllTrackMix();

    m_audio = new_fluid_audio_driver2(m_settings, &AudioFxProcessor::audioCallback, &m_audioFx);
    if (!m_audio) {
        m_audioFx.setSynth(nullptr);
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        reportError(QStringLiteral("Falha ao iniciar o áudio"),
                    QStringLiteral("Não foi possível abrir o backend de áudio padrão."));
        emit engineRunningChanged();
        return;
    }

    m_audioMeterTimer->start();
    m_midiInputRunning = openMidiInput();
    emit midiInputRunningChanged();

    qCInfo(lcStudioSynth) << "Motor FluidSynth iniciado:" << fluid_version_str();
    setStatus(QString("Motor ativo · FluidSynth %1 · MIDI %2")
                  .arg(QString::fromLatin1(fluid_version_str()))
                  .arg(m_midiInputRunning ? "ALSA habilitado" : "indisponível"));
    emit engineRunningChanged();
}

void StudioController::stopEngine()
{
    qCInfo(lcStudioSynth) << "Encerrando motor FluidSynth";
    if (m_audioMeterTimer)
        m_audioMeterTimer->stop();
    closeMidiInput();
    if (m_synth) {
        for (int channel = 0; channel < 256; ++channel)
            fluid_synth_all_sounds_off(m_synth, channel);
        if (m_audio)
            QThread::msleep(80);
    }
    if (m_midiInputRunning) {
        m_midiInputRunning = false;
        emit midiInputRunningChanged();
    }

    if (m_audio) {
        delete_fluid_audio_driver(m_audio);
        m_audio = nullptr;
    }
    m_audioFx.setSynth(nullptr);
    m_audioFx.reset();
    if (m_synth) {
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
    }
    if (m_settings) {
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
    }

    m_soundFontId = -1;
    m_soundFonts.clear();
    m_soundFontPaths.clear();
    m_soundFontIds.clear();
    m_presets.clear();
    m_activeSoundFont.clear();
    m_recentMidiEvents.clear();
    emit recentMidiEventsChanged();

    for (Track &track : m_tracks)
        track.layers.clear();
    scheduleTracksChanged();

    emit soundFontsChanged();
    emit presetsChanged();
    setStatus("Motor parado");
    emit engineRunningChanged();
}

void StudioController::chooseSoundFont()
{
    QWidget *parentWindow = QApplication::activeWindow();
    const QString path = QFileDialog::getOpenFileName(
        parentWindow,
        "Selecionar SoundFont",
        QDir::homePath(),
        "SoundFonts (*.sf2 *.sf3);;Todos os arquivos (*)");
    if (!path.isEmpty())
        loadSoundFont(path);
}

bool StudioController::loadSoundFont(const QString &path)
{
    if (!m_synth)
        startEngine();
    if (!m_synth)
        return false;

    const QFileInfo fileInfo(path);
    if (!fileInfo.exists() || !fileInfo.isFile()) {
        reportError(QStringLiteral("SoundFont não encontrado"), path);
        return false;
    }

    const QString canonicalPath = fileInfo.canonicalFilePath();
    const int existingIndex = m_soundFontPaths.indexOf(canonicalPath);
    if (existingIndex >= 0) {
        activateSoundFont(m_soundFonts.value(existingIndex));
        return true;
    }

    const int soundFontId = fluid_synth_sfload(m_synth, canonicalPath.toUtf8().constData(), 0);
    if (soundFontId < 0) {
        reportError(QStringLiteral("Falha ao carregar SoundFont"),
                    QStringLiteral("O FluidSynth não conseguiu carregar o arquivo selecionado."));
        return false;
    }

    m_soundFontId = soundFontId;
    m_activeSoundFont = fileInfo.fileName();
    m_soundFontPaths.append(canonicalPath);
    m_soundFontIds.append(soundFontId);
    m_soundFonts.append(m_activeSoundFont);

    refreshPresets();
    emit soundFontsChanged();
    qCInfo(lcStudioSynth) << "SoundFont carregado:" << canonicalPath;
    setStatus("SoundFont carregado: " + m_activeSoundFont);
    return true;
}

void StudioController::activateSoundFont(const QString &name)
{
    const int index = m_soundFonts.indexOf(name);
    if (index < 0 || index >= m_soundFontIds.size())
        return;
    m_soundFontId = m_soundFontIds.at(index);
    m_activeSoundFont = m_soundFonts.at(index);
    refreshPresets();
    emit soundFontsChanged();
    setStatus("SoundFont ativo: " + m_activeSoundFont);
}

void StudioController::refreshPresets()
{
    m_presets.clear();
    if (m_synth && m_soundFontId >= 0) {
        fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, m_soundFontId);
        if (soundFont) {
            fluid_sfont_iteration_start(soundFont);
            fluid_preset_t *preset = nullptr;
            while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
                m_presets.append(
                    QString("%1 · Banco %2 · Programa %3")
                        .arg(QString::fromUtf8(fluid_preset_get_name(preset)))
                        .arg(fluid_preset_get_banknum(preset))
                        .arg(fluid_preset_get_num(preset)));
            }
        }
    }
    emit presetsChanged();
}

QStringList StudioController::presetsForSoundFont(const QString &name) const
{
    QStringList result;
    if (!m_synth)
        return result;
    const int soundFontIndex = m_soundFonts.indexOf(name);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size())
        return result;

    fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, m_soundFontIds.at(soundFontIndex));
    if (!soundFont)
        return result;

    fluid_sfont_iteration_start(soundFont);
    fluid_preset_t *preset = nullptr;
    while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
        result.append(
            QString("%1 · Banco %2 · Programa %3")
                .arg(QString::fromUtf8(fluid_preset_get_name(preset)))
                .arg(fluid_preset_get_banknum(preset))
                .arg(fluid_preset_get_num(preset)));
    }
    return result;
}

int StudioController::addTrack()
{
    if (m_tracks.size() >= MaximumTrackCount) {
        setStatus(QStringLiteral("Limite de %1 faixas atingido").arg(MaximumTrackCount));
        return -1;
    }

    Track track;
    track.id = m_nextTrackId++;
    track.name = uniqueTrackName(QStringLiteral("Faixa %1").arg(m_tracks.size() + 1));
    track.midiChannel = m_tracks.size() % 16;
    m_tracks.append(track);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Nova faixa criada: %1").arg(track.name));
    return m_tracks.size() - 1;
}

void StudioController::removeTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (m_tracks.size() <= 1) {
        setStatus(QStringLiteral("O mixer precisa manter ao menos uma faixa"));
        return;
    }

    silenceTrack(trackIndex);
    const QString removedName = m_tracks.at(trackIndex).name;
    m_tracks.removeAt(trackIndex);
    applyAllTrackMix();
    setStatus(QStringLiteral("Faixa removida: %1").arg(removedName));
}

void StudioController::duplicateTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (m_tracks.size() >= MaximumTrackCount) {
        setStatus(QStringLiteral("Limite de %1 faixas atingido").arg(MaximumTrackCount));
        return;
    }

    const Track source = m_tracks.at(trackIndex);
    Track copy = source;
    copy.id = m_nextTrackId++;
    copy.name = uniqueTrackName(source.name.left(23) + QStringLiteral(" (cópia)"));
    copy.solo = false; // Solo é exclusivo entre faixas; a cópia não herda o solo global.
    copy.layers.clear();
    m_tracks.append(copy);
    const int destinationIndex = m_tracks.size() - 1;

    for (const InstrumentLayer &sourceLayer : source.layers) {
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0 ||
            fluid_synth_program_select(m_synth, synthChannel,
                                       sourceLayer.soundFontId,
                                       sourceLayer.bank, sourceLayer.program) != FLUID_OK) {
            silenceTrack(destinationIndex);
            m_tracks.removeAt(destinationIndex);
            setStatus(QStringLiteral("Não foi possível duplicar: limite de camadas ou preset indisponível"));
            return;
        }
        InstrumentLayer layer = sourceLayer;
        layer.synthChannel = synthChannel;
        m_tracks[destinationIndex].layers.append(layer);
    }

    applyTrackMix(destinationIndex);
    scheduleTracksChanged();
    setStatus(QStringLiteral("Faixa duplicada: %1").arg(m_tracks.at(destinationIndex).name));
}

void StudioController::setTrackName(int trackIndex, const QString &name)
{
    if (!validTrackIndex(trackIndex))
        return;
    const QString cleanName = name.trimmed();
    if (cleanName.isEmpty() || cleanName.size() > 32) {
        reportError(QStringLiteral("Nome de faixa inválido"),
                    QStringLiteral("Use entre 1 e 32 caracteres."));
        return;
    }
    for (int i = 0; i < m_tracks.size(); ++i) {
        if (i != trackIndex && m_tracks.at(i).name.compare(cleanName, Qt::CaseInsensitive) == 0) {
            reportError(QStringLiteral("Nome de faixa em uso"),
                        QStringLiteral("Já existe outra faixa com esse nome."));
            return;
        }
    }
    m_tracks[trackIndex].name = uniqueTrackName(cleanName, trackIndex);
    scheduleTracksChanged();
}

void StudioController::setTrackMidiChannel(int trackIndex, int midiChannel)
{
    if (!validTrackIndex(trackIndex) || midiChannel < -1 || midiChannel > 15)
        return;
    Track &track = m_tracks[trackIndex];
    if (track.midiChannel == midiChannel)
        return;
    silenceTrack(trackIndex);
    track.midiChannel = midiChannel;
    scheduleTracksChanged();
    setStatus(midiChannel < 0
                  ? QStringLiteral("%1 recebe todos os canais MIDI").arg(track.name)
                  : QString("%1 recebe MIDI %2").arg(track.name).arg(midiChannel + 1));
}

void StudioController::setTrackVolume(int trackIndex, double value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].volume = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackPan(int trackIndex, double value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].pan = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackMute(int trackIndex, bool muted)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].muted = muted;
    if (muted)
        silenceTrack(trackIndex);
    applyAllTrackMix();
}

void StudioController::setTrackSolo(int trackIndex, bool solo)
{
    if (!validTrackIndex(trackIndex))
        return;
    if (solo) {
        for (int i = 0; i < m_tracks.size(); ++i) {
            m_tracks[i].solo = (i == trackIndex);
        }
    } else {
        m_tracks[trackIndex].solo = false;
    }
    applyAllTrackMix();
}

void StudioController::setTrackReverbSend(int trackIndex, int value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].reverbSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setTrackChorusSend(int trackIndex, int value)
{
    if (!validTrackIndex(trackIndex))
        return;
    m_tracks[trackIndex].chorusSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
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

void StudioController::panicTrack(int trackIndex)
{
    if (!validTrackIndex(trackIndex) || !m_synth)
        return;
    silenceTrack(trackIndex);
    setStatus(QStringLiteral("Pânico executado em %1").arg(m_tracks.at(trackIndex).name));
}

void StudioController::resetMixer()
{
    for (Track &track : m_tracks) {
        track.volume = 1.0;
        track.pan = 0.5;
        track.muted = false;
        track.solo = false;
        track.reverbSend = 40;
        track.chorusSend = 0;
        for (InstrumentLayer &layer : track.layers) {
            layer.volume = 1.0;
            layer.pan = 0.5;
            layer.muted = false;
            layer.solo = false;
            layer.reverbSend = ReverbTrimNeutral;
            layer.chorusSend = 0;
        }
    }
    applyAllTrackMix();
    setStatus(QStringLiteral("Mixer restaurado aos valores padrão"));
}

void StudioController::selectPreset(int trackIndex, int presetIndex)
{
    selectPreset(trackIndex, m_activeSoundFont, presetIndex);
}

void StudioController::selectPreset(int trackIndex, const QString &soundFontName, int presetIndex)
{
    if (!m_synth || !validTrackIndex(trackIndex) || soundFontName.isEmpty()) {
        setStatus("Selecione um SoundFont e uma faixa válidos");
        return;
    }

    const int soundFontIndex = m_soundFonts.indexOf(soundFontName);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size()) {
        setStatus("SoundFont selecionado não está carregado");
        return;
    }

    const int soundFontId = m_soundFontIds.at(soundFontIndex);
    fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, soundFontId);
    if (!soundFont)
        return;

    fluid_sfont_iteration_start(soundFont);
    fluid_preset_t *preset = nullptr;
    int index = 0;
    while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
        if (index++ != presetIndex)
            continue;

        if (m_tracks.at(trackIndex).layers.size() >= MaximumSynthLayers) {
            setStatus(QStringLiteral("Limite de instrumentos por faixa atingido"));
            return;
        }
        const int bank = fluid_preset_get_banknum(preset);
        const int program = fluid_preset_get_num(preset);
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0) {
            setStatus(QStringLiteral("Limite de %1 instrumentos no motor atingido").arg(MaximumSynthLayers));
            return;
        }
        if (fluid_synth_program_select(m_synth, synthChannel, soundFontId, bank, program) != FLUID_OK) {
            setStatus("O FluidSynth não conseguiu atribuir o preset à nova camada");
            return;
        }

        InstrumentLayer layer;
        layer.synthChannel = synthChannel;
        layer.soundFontId = soundFontId;
        layer.bank = bank;
        layer.program = program;
        layer.soundFontName = soundFontName;
        layer.soundFontPath = m_soundFontPaths.value(soundFontIndex);
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
        m_tracks[trackIndex].layers.append(layer);
        applyTrackMix(trackIndex);
        setStatus(QString("%1 instrumento(s) em %2")
                      .arg(m_tracks.at(trackIndex).layers.size())
                      .arg(m_tracks.at(trackIndex).name));
        return;
    }

    setStatus("Preset não encontrado no SoundFont selecionado");
}

void StudioController::replaceLayerPreset(int trackIndex, int layerIndex,
                                              const QString &soundFontName, int presetIndex)
{
    if (!m_synth || !validLayerIndex(trackIndex, layerIndex) || soundFontName.isEmpty()) {
        setStatus(QStringLiteral("Selecione uma camada, SoundFont e preset válidos"));
        return;
    }

    const int soundFontIndex = m_soundFonts.indexOf(soundFontName);
    if (soundFontIndex < 0 || soundFontIndex >= m_soundFontIds.size()) {
        setStatus(QStringLiteral("SoundFont selecionado não está carregado"));
        return;
    }

    const int soundFontId = m_soundFontIds.at(soundFontIndex);
    fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, soundFontId);
    if (!soundFont)
        return;

    fluid_sfont_iteration_start(soundFont);
    fluid_preset_t *preset = nullptr;
    int index = 0;
    while ((preset = fluid_sfont_iteration_next(soundFont)) != nullptr) {
        if (index++ != presetIndex)
            continue;

        const int bank = fluid_preset_get_banknum(preset);
        const int program = fluid_preset_get_num(preset);
        InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];

        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
        if (fluid_synth_program_select(m_synth, layer.synthChannel,
                                       soundFontId, bank, program) != FLUID_OK) {
            setStatus(QStringLiteral("O FluidSynth não conseguiu substituir o preset"));
            return;
        }

        layer.soundFontId = soundFontId;
        layer.bank = bank;
        layer.program = program;
        layer.soundFontName = soundFontName;
        layer.soundFontPath = m_soundFontPaths.value(soundFontIndex);
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));

        applyTrackMix(trackIndex);
        setStatus(QStringLiteral("Preset substituído: %1").arg(layer.presetName));
        return;
    }

    setStatus(QStringLiteral("Preset não encontrado no SoundFont selecionado"));
}

void StudioController::removeLayer(int trackIndex, int layerIndex)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    if (m_synth)
        fluid_synth_all_sounds_off(m_synth, m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel);

    const QString presetName = m_tracks.at(trackIndex).layers.at(layerIndex).presetName;
    m_tracks[trackIndex].layers.removeAt(layerIndex);
    applyTrackMix(trackIndex);
    setStatus(QStringLiteral("Instrumento removido: %1").arg(presetName));
}

void StudioController::setLayerVolume(int trackIndex, int layerIndex, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].volume = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerPan(int trackIndex, int layerIndex, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].pan = std::clamp(value, 0.0, 1.0);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerMute(int trackIndex, int layerIndex, bool muted)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].muted = muted;
    if (muted && m_synth)
        fluid_synth_all_sounds_off(m_synth, m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerSolo(int trackIndex, int layerIndex, bool solo)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    Track &track = m_tracks[trackIndex];
    if (solo) {
        for (int i = 0; i < track.layers.size(); ++i) {
            track.layers[i].solo = (i == layerIndex);
        }
    } else {
        track.layers[layerIndex].solo = false;
    }
    applyTrackMix(trackIndex);
}

void StudioController::setLayerKeyRange(int trackIndex, int layerIndex, int lowKey, int highKey)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    if (lowKey < 0 || highKey > 127 || lowKey > highKey) {
        reportError(QStringLiteral("Zona de teclado inválida"),
                    QStringLiteral("A nota inicial deve ser menor ou igual à nota final, entre 0 e 127."));
        return;
    }

    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    if (layer.lowKey == lowKey && layer.highKey == highKey)
        return;
    if (m_synth)
        fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
    layer.lowKey = lowKey;
    layer.highKey = highKey;
    scheduleTracksChanged();
    setStatus(QString("Zona da camada atualizada: %1–%2").arg(lowKey).arg(highKey));
}

void StudioController::setLayerReverbSend(int trackIndex, int layerIndex, int value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].reverbSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerChorusSend(int trackIndex, int layerIndex, int value)
{
    if (!validLayerIndex(trackIndex, layerIndex))
        return;
    m_tracks[trackIndex].layers[layerIndex].chorusSend = std::clamp(value, 0, 127);
    applyTrackMix(trackIndex);
}

void StudioController::setLayerSynthesisParameter(int trackIndex, int layerIndex,
                                                       const QString &parameter, double value)
{
    if (!validLayerIndex(trackIndex, layerIndex) || !std::isfinite(value))
        return;

    InstrumentLayer &layer = m_tracks[trackIndex].layers[layerIndex];
    if (parameter == QStringLiteral("ampAttackScale"))
        layer.ampAttackScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("ampDecayScale"))
        layer.ampDecayScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("ampSustainDb"))
        layer.ampSustainDb = std::clamp(value, 0.0, 48.0);
    else if (parameter == QStringLiteral("ampReleaseScale"))
        layer.ampReleaseScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterAttackScale"))
        layer.filterAttackScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterDecayScale"))
        layer.filterDecayScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterSustainPercent"))
        layer.filterSustainPercent = std::clamp(value, 0.0, 100.0);
    else if (parameter == QStringLiteral("filterReleaseScale"))
        layer.filterReleaseScale = std::clamp(value, 0.125, 8.0);
    else if (parameter == QStringLiteral("filterCutoffHz"))
        layer.filterCutoffHz = std::clamp(value, 20.0, 20000.0);
    else if (parameter == QStringLiteral("filterResonanceCb"))
        layer.filterResonanceCb = std::clamp(value, 0.0, 960.0);
    else if (parameter == QStringLiteral("filterEnvAmountCents"))
        layer.filterEnvAmountCents = std::clamp(value, -12000.0, 12000.0);
    else if (parameter == QStringLiteral("vibratoRateScale"))
        layer.vibratoRateScale = std::clamp(value, 0.1, 10.0);
    else if (parameter == QStringLiteral("vibratoDepthCents"))
        layer.vibratoDepthCents = std::clamp(value, 0.0, 1200.0);
    else if (parameter == QStringLiteral("transposeSemitones"))
        layer.transposeSemitones = std::clamp(value, -24.0, 24.0);
    else if (parameter == QStringLiteral("fineTuneCents"))
        layer.fineTuneCents = std::clamp(value, -100.0, 100.0);
    else
        return;

    applyLayerSynthesis(layer);
    scheduleTracksChanged();
}

void StudioController::testLayer(int trackIndex, int layerIndex)
{
    if (!m_synth || !validLayerIndex(trackIndex, layerIndex))
        return;
    const int synthChannel = m_tracks.at(trackIndex).layers.at(layerIndex).synthChannel;
    fluid_synth_noteon(m_synth, synthChannel, 60, 92);
    QTimer::singleShot(420, this, [this, synthChannel]() {
        if (m_synth)
            fluid_synth_noteoff(m_synth, synthChannel, 60);
    });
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

void StudioController::setMasterVolume(double value)
{
    m_masterVolume = std::clamp(value, 0.0, 1.0);
    if (m_synth)
        fluid_synth_set_gain(m_synth, static_cast<float>(m_masterVolume));
    emit masterVolumeChanged();
}

void StudioController::setAudioFxParameter(const QString &name, double value)
{
    m_audioFx.setParameter(name, value);
    emit audioFxChanged();
}

void StudioController::setAudioFxEnabled(const QString &name, bool enabled)
{
    m_audioFx.setEnabled(name, enabled);
    emit audioFxChanged();
}

void StudioController::setEffects(bool reverb, bool chorus)
{
    m_reverb = reverb;
    m_chorus = chorus;
    if (m_synth) {
        fluid_synth_reverb_on(m_synth, -1, reverb ? 1 : 0);
        fluid_synth_chorus_on(m_synth, -1, chorus ? 1 : 0);
    }
    emit effectsChanged();
}

void StudioController::applyEffectParameters()
{
    if (!m_synth)
        return;

    fluid_synth_set_reverb_group_roomsize(m_synth, -1, m_reverbRoomSize);
    fluid_synth_set_reverb_group_damp(m_synth, -1, m_reverbDamping);
    fluid_synth_set_reverb_group_width(m_synth, -1, m_reverbWidth);
    fluid_synth_set_reverb_group_level(m_synth, -1, m_reverbLevel);

    fluid_synth_set_chorus_group_nr(m_synth, -1, m_chorusVoices);
    fluid_synth_set_chorus_group_level(m_synth, -1, m_chorusLevel);
    fluid_synth_set_chorus_group_speed(m_synth, -1, m_chorusSpeed);
    fluid_synth_set_chorus_group_depth(m_synth, -1, m_chorusDepth);
    fluid_synth_set_chorus_group_type(m_synth, -1, m_chorusType);
}

void StudioController::setReverbParameters(double roomSize, double damping,
                                           double width, double level)
{
    if (!std::isfinite(roomSize) || !std::isfinite(damping) ||
        !std::isfinite(width) || !std::isfinite(level))
        return;

    m_reverbRoomSize = std::clamp(roomSize, 0.0, 1.0);
    m_reverbDamping = std::clamp(damping, 0.0, 1.0);
    m_reverbWidth = std::clamp(width, 0.0, 100.0);
    m_reverbLevel = std::clamp(level, 0.0, 1.0);
    applyEffectParameters();
    emit effectsChanged();
}

void StudioController::setChorusParameters(int voices, double level, double speed,
                                           double depth, int type)
{
    if (!std::isfinite(level) || !std::isfinite(speed) || !std::isfinite(depth))
        return;

    m_chorusVoices = std::clamp(voices, 0, 99);
    m_chorusLevel = std::clamp(level, 0.0, 10.0);
    m_chorusSpeed = std::clamp(speed, 0.1, 5.0);
    m_chorusDepth = std::clamp(depth, 0.0, 21.0);
    m_chorusType = std::clamp(type, 0, 1);
    applyEffectParameters();
    emit effectsChanged();
}

QString StudioController::scenesDirectory() const
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/scenes";
}

QStringList StudioController::scenes() const
{
    QDir directory(scenesDirectory());
    QStringList result;
    for (const QString &file : directory.entryList({"*.json"}, QDir::Files)) {
        const QString name = QFileInfo(file).completeBaseName();
        if (isValidSceneName(name))
            result << name;
    }
    return result;
}

QJsonObject StudioController::captureScene() const
{
    QJsonObject scene;
    scene.insert(QStringLiteral("version"), 5);
    scene.insert(QStringLiteral("audioFx"), QJsonObject::fromVariantMap(m_audioFx.parameters()));
    scene.insert(QStringLiteral("soundFont"), m_activeSoundFont);
    scene.insert(QStringLiteral("reverb"), m_reverb);
    scene.insert(QStringLiteral("chorus"), m_chorus);
    scene.insert(QStringLiteral("masterVolume"), m_masterVolume);
    scene.insert(QStringLiteral("reverbRoomSize"), m_reverbRoomSize);
    scene.insert(QStringLiteral("reverbDamping"), m_reverbDamping);
    scene.insert(QStringLiteral("reverbWidth"), m_reverbWidth);
    scene.insert(QStringLiteral("reverbLevel"), m_reverbLevel);
    scene.insert(QStringLiteral("chorusVoices"), m_chorusVoices);
    scene.insert(QStringLiteral("chorusLevel"), m_chorusLevel);
    scene.insert(QStringLiteral("chorusSpeed"), m_chorusSpeed);
    scene.insert(QStringLiteral("chorusDepth"), m_chorusDepth);
    scene.insert(QStringLiteral("chorusType"), m_chorusType);

    QJsonArray tracks;
    for (const Track &track : m_tracks) {
        QJsonObject trackObject;
        trackObject.insert(QStringLiteral("id"), track.id);
        trackObject.insert(QStringLiteral("name"), track.name);
        trackObject.insert(QStringLiteral("midiChannel"), track.midiChannel);
        trackObject.insert(QStringLiteral("volume"), track.volume);
        trackObject.insert(QStringLiteral("pan"), track.pan);
        trackObject.insert(QStringLiteral("muted"), track.muted);
        trackObject.insert(QStringLiteral("solo"), track.solo);
        trackObject.insert(QStringLiteral("reverbSend"), track.reverbSend);
        trackObject.insert(QStringLiteral("chorusSend"), track.chorusSend);

        QJsonArray layers;
        for (const InstrumentLayer &layer : track.layers) {
            QJsonObject layerObject;
            layerObject.insert(QStringLiteral("soundFont"), layer.soundFontName);
            layerObject.insert(QStringLiteral("soundFontPath"), layer.soundFontPath);
            layerObject.insert(QStringLiteral("bank"), layer.bank);
            layerObject.insert(QStringLiteral("program"), layer.program);
            layerObject.insert(QStringLiteral("volume"), layer.volume);
            layerObject.insert(QStringLiteral("pan"), layer.pan);
            layerObject.insert(QStringLiteral("muted"), layer.muted);
            layerObject.insert(QStringLiteral("solo"), layer.solo);
            layerObject.insert(QStringLiteral("lowKey"), layer.lowKey);
            layerObject.insert(QStringLiteral("highKey"), layer.highKey);
            layerObject.insert(QStringLiteral("reverbSend"), layer.reverbSend);
            layerObject.insert(QStringLiteral("chorusSend"), layer.chorusSend);
            layerObject.insert(QStringLiteral("ampAttackScale"), layer.ampAttackScale);
            layerObject.insert(QStringLiteral("ampDecayScale"), layer.ampDecayScale);
            layerObject.insert(QStringLiteral("ampSustainDb"), layer.ampSustainDb);
            layerObject.insert(QStringLiteral("ampReleaseScale"), layer.ampReleaseScale);
            layerObject.insert(QStringLiteral("filterAttackScale"), layer.filterAttackScale);
            layerObject.insert(QStringLiteral("filterDecayScale"), layer.filterDecayScale);
            layerObject.insert(QStringLiteral("filterSustainPercent"), layer.filterSustainPercent);
            layerObject.insert(QStringLiteral("filterReleaseScale"), layer.filterReleaseScale);
            layerObject.insert(QStringLiteral("filterCutoffHz"), layer.filterCutoffHz);
            layerObject.insert(QStringLiteral("filterResonanceCb"), layer.filterResonanceCb);
            layerObject.insert(QStringLiteral("filterEnvAmountCents"), layer.filterEnvAmountCents);
            layerObject.insert(QStringLiteral("vibratoRateScale"), layer.vibratoRateScale);
            layerObject.insert(QStringLiteral("vibratoDepthCents"), layer.vibratoDepthCents);
            layerObject.insert(QStringLiteral("transposeSemitones"), layer.transposeSemitones);
            layerObject.insert(QStringLiteral("fineTuneCents"), layer.fineTuneCents);
            layers.append(layerObject);
        }
        trackObject.insert(QStringLiteral("layers"), layers);
        tracks.append(trackObject);
    }
    scene.insert(QStringLiteral("tracks"), tracks);
    return scene;
}

bool StudioController::validateSceneObject(const QJsonObject &scene, QString *errorMessage)
{
    auto fail = [errorMessage](const QString &message) {
        if (errorMessage)
            *errorMessage = message;
        return false;
    };

    const QJsonValue versionValue = scene.value(QStringLiteral("version"));
    const int version = versionValue.isUndefined() ? 0 : versionValue.toInt(-1);
    if (version < 0 || version > 5)
        return fail(QStringLiteral("Versão de cena não suportada."));

    const QJsonValue masterVolume = scene.value(QStringLiteral("masterVolume"));
    const QJsonValue reverb = scene.value(QStringLiteral("reverb"));
    const QJsonValue chorus = scene.value(QStringLiteral("chorus"));
    const QJsonValue activeSoundFont = scene.value(QStringLiteral("soundFont"));
    if ((!masterVolume.isUndefined() &&
         (!masterVolume.isDouble() || masterVolume.toDouble() < 0.0 || masterVolume.toDouble() > 1.0)) ||
        (!reverb.isUndefined() && !reverb.isBool()) ||
        (!chorus.isUndefined() && !chorus.isBool()) ||
        (!activeSoundFont.isUndefined() && !activeSoundFont.isString()))
        return fail(QStringLiteral("Metadados principais da cena inválidos."));

    auto isIntegerInRange = [](const QJsonValue &value, int minimum, int maximum) {
        return value.isDouble() && std::floor(value.toDouble()) == value.toDouble() &&
               value.toDouble() >= minimum && value.toDouble() <= maximum;
    };
    auto isRealInRange = [](const QJsonValue &value, double minimum, double maximum) {
        return value.isDouble() && value.toDouble() >= minimum && value.toDouble() <= maximum;
    };
    auto isBoolOrMissing = [](const QJsonValue &value) {
        return value.isUndefined() || value.isBool();
    };
    auto isIntOrMissing = [&isIntegerInRange](const QJsonValue &value, int minimum, int maximum) {
        return value.isUndefined() || isIntegerInRange(value, minimum, maximum);
    };
    auto isRealOrMissing = [&isRealInRange](const QJsonValue &value, double minimum, double maximum) {
        return value.isUndefined() || isRealInRange(value, minimum, maximum);
    };

    if (!isRealOrMissing(scene.value(QStringLiteral("reverbRoomSize")), 0.0, 1.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbDamping")), 0.0, 1.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbWidth")), 0.0, 100.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("reverbLevel")), 0.0, 1.0) ||
        !isIntOrMissing(scene.value(QStringLiteral("chorusVoices")), 0, 99) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusLevel")), 0.0, 10.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusSpeed")), 0.1, 5.0) ||
        !isRealOrMissing(scene.value(QStringLiteral("chorusDepth")), 0.0, 21.0) ||
        !isIntOrMissing(scene.value(QStringLiteral("chorusType")), 0, 1))
        return fail(QStringLiteral("Parâmetros globais de efeitos inválidos."));

    const QJsonValue audioFxValue = scene.value(QStringLiteral("audioFx"));
    if (!audioFxValue.isUndefined()) {
        if (!audioFxValue.isObject())
            return fail(QStringLiteral("Configuração de processamento master inválida."));
        const QJsonObject audioFx = audioFxValue.toObject();
        const QSet<QString> booleanKeys = {
            QStringLiteral("eq"), QStringLiteral("filters"), QStringLiteral("gate"),
            QStringLiteral("compressor"), QStringLiteral("drive"), QStringLiteral("delay"),
            QStringLiteral("stereo"), QStringLiteral("limiter")
        };
        const QHash<QString, QPair<double, double>> numericRanges = {
            {QStringLiteral("inputGainDb"), {-24.0, 24.0}},
            {QStringLiteral("outputGainDb"), {-24.0, 12.0}},
            {QStringLiteral("highPassHz"), {20.0, 1000.0}},
            {QStringLiteral("lowPassHz"), {1000.0, 20000.0}},
            {QStringLiteral("lowEqDb"), {-12.0, 12.0}},
            {QStringLiteral("midEqDb"), {-12.0, 12.0}},
            {QStringLiteral("highEqDb"), {-12.0, 12.0}},
            {QStringLiteral("gateThresholdDb"), {-80.0, -12.0}},
            {QStringLiteral("compressorThresholdDb"), {-48.0, 0.0}},
            {QStringLiteral("compressorRatio"), {1.0, 20.0}},
            {QStringLiteral("compressorAttackMs"), {0.1, 100.0}},
            {QStringLiteral("compressorReleaseMs"), {10.0, 1000.0}},
            {QStringLiteral("driveDb"), {0.0, 24.0}},
            {QStringLiteral("delayTimeMs"), {1.0, 1900.0}},
            {QStringLiteral("delayFeedback"), {0.0, 0.92}},
            {QStringLiteral("delayMix"), {0.0, 1.0}},
            {QStringLiteral("stereoWidth"), {0.0, 2.0}},
            {QStringLiteral("limiterCeilingDb"), {-12.0, 0.0}}
        };
        for (auto it = audioFx.constBegin(); it != audioFx.constEnd(); ++it) {
            if (booleanKeys.contains(it.key())) {
                if (!it.value().isBool())
                    return fail(QStringLiteral("Chave liga/desliga de efeito inválida."));
            } else if (numericRanges.contains(it.key())) {
                const auto range = numericRanges.value(it.key());
                if (!it.value().isDouble() || !std::isfinite(it.value().toDouble()) ||
                    it.value().toDouble() < range.first || it.value().toDouble() > range.second)
                    return fail(QStringLiteral("Parâmetro de efeito fora do intervalo permitido."));
            } else {
                return fail(QStringLiteral("A cena contém um parâmetro de áudio desconhecido."));
            }
        }
    }

    if (version >= 3) {
        const QJsonValue tracksValue = scene.value(QStringLiteral("tracks"));
        if (!tracksValue.isArray() || tracksValue.toArray().isEmpty() ||
            tracksValue.toArray().size() > MaximumTrackCount)
            return fail(QStringLiteral("A cena precisa conter entre 1 e 16 faixas."));

        QSet<int> trackIds;
        QSet<QString> trackNames;
        int totalLayers = 0;
        for (const QJsonValue &trackValue : tracksValue.toArray()) {
            if (!trackValue.isObject())
                return fail(QStringLiteral("Estrutura de faixa inválida."));
            const QJsonObject track = trackValue.toObject();
            const QJsonValue id = track.value(QStringLiteral("id"));
            const QJsonValue name = track.value(QStringLiteral("name"));
            const QJsonValue midiChannel = track.value(QStringLiteral("midiChannel"));
            const QString normalizedTrackName = name.toString().trimmed().toCaseFolded();
            if (!isIntegerInRange(id, 0, 1000000) || trackIds.contains(id.toInt()) ||
                !name.isString() || normalizedTrackName.isEmpty() || name.toString().size() > 32 ||
                trackNames.contains(normalizedTrackName) ||
                !isIntegerInRange(midiChannel, -1, 15) ||
                !isRealOrMissing(track.value(QStringLiteral("volume")), 0.0, 1.0) ||
                !isRealOrMissing(track.value(QStringLiteral("pan")), 0.0, 1.0) ||
                !isBoolOrMissing(track.value(QStringLiteral("muted"))) ||
                !isBoolOrMissing(track.value(QStringLiteral("solo"))) ||
                !isIntOrMissing(track.value(QStringLiteral("reverbSend")), 0, 127) ||
                !isIntOrMissing(track.value(QStringLiteral("chorusSend")), 0, 127))
                return fail(QStringLiteral("Dados de faixa inválidos."));
            trackIds.insert(id.toInt());
            trackNames.insert(normalizedTrackName);

            const QJsonValue layersValue = track.value(QStringLiteral("layers"));
            if (!layersValue.isArray())
                return fail(QStringLiteral("Lista de instrumentos inválida."));
            totalLayers += layersValue.toArray().size();
            if (totalLayers > MaximumSynthLayers)
                return fail(QStringLiteral("A cena excede o limite de 240 instrumentos."));

            for (const QJsonValue &layerValue : layersValue.toArray()) {
                if (!layerValue.isObject())
                    return fail(QStringLiteral("Instrumento inválido."));
                const QJsonObject layer = layerValue.toObject();
                const QJsonValue font = layer.value(QStringLiteral("soundFont"));
                const QJsonValue path = layer.value(QStringLiteral("soundFontPath"));
                const QJsonValue bank = layer.value(QStringLiteral("bank"));
                const QJsonValue program = layer.value(QStringLiteral("program"));
                if (!font.isString() ||
                    (!path.isUndefined() && !path.isString()) ||
                    !isIntOrMissing(bank, 0, 16383) ||
                    !isIntOrMissing(program, 0, 127) ||
                    !isRealOrMissing(layer.value(QStringLiteral("volume")), 0.0, 1.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("pan")), 0.0, 1.0) ||
                    !isBoolOrMissing(layer.value(QStringLiteral("muted"))) ||
                    !isBoolOrMissing(layer.value(QStringLiteral("solo"))) ||
                    !isIntOrMissing(layer.value(QStringLiteral("lowKey")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("highKey")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("reverbSend")), 0, 127) ||
                    !isIntOrMissing(layer.value(QStringLiteral("chorusSend")), 0, 127) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampAttackScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampDecayScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampSustainDb")), 0.0, 48.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("ampReleaseScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterAttackScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterDecayScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterSustainPercent")), 0.0, 100.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterReleaseScale")), 0.125, 8.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterCutoffHz")), 20.0, 20000.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterResonanceCb")), 0.0, 960.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("filterEnvAmountCents")), -12000.0, 12000.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("vibratoRateScale")), 0.1, 10.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("vibratoDepthCents")), 0.0, 1200.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("transposeSemitones")), -24.0, 24.0) ||
                    !isRealOrMissing(layer.value(QStringLiteral("fineTuneCents")), -100.0, 100.0))
                    return fail(QStringLiteral("Parâmetros de instrumento inválidos."));
                const int low = layer.value(QStringLiteral("lowKey")).toInt(0);
                const int high = layer.value(QStringLiteral("highKey")).toInt(127);
                if (low > high)
                    return fail(QStringLiteral("Zona de teclado inválida."));
            }
        }
        return true;
    }

    auto validateNumericArray = [&scene, &isRealInRange, &isIntegerInRange](const QString &key,
                                                                           double minimum,
                                                                           double maximum,
                                                                           bool integer) {
        const QJsonValue value = scene.value(key);
        if (value.isUndefined())
            return true;
        if (!value.isArray() || value.toArray().size() > 16)
            return false;
        for (const QJsonValue &entry : value.toArray()) {
            if (integer ? !isIntegerInRange(entry, static_cast<int>(minimum), static_cast<int>(maximum))
                        : !isRealInRange(entry, minimum, maximum))
                return false;
        }
        return true;
    };
    auto validateBoolArray = [&scene](const QString &key) {
        const QJsonValue value = scene.value(key);
        if (value.isUndefined())
            return true;
        if (!value.isArray() || value.toArray().size() > 16)
            return false;
        for (const QJsonValue &entry : value.toArray())
            if (!entry.isBool())
                return false;
        return true;
    };

    if (!validateNumericArray(QStringLiteral("volumes"), 0.0, 1.0, false) ||
        !validateNumericArray(QStringLiteral("pans"), 0.0, 1.0, false) ||
        !validateBoolArray(QStringLiteral("mutes")) ||
        !validateBoolArray(QStringLiteral("solos")) ||
        !validateNumericArray(QStringLiteral("programs"), 0.0, 127.0, true) ||
        !validateNumericArray(QStringLiteral("reverbSends"), 0.0, 1.0, false) ||
        !validateNumericArray(QStringLiteral("chorusSends"), 0.0, 1.0, false))
        return fail(QStringLiteral("Arrays de canais inválidos."));

    const QJsonValue channelLayersValue = scene.value(QStringLiteral("channelLayers"));
    if (!channelLayersValue.isUndefined() &&
        (!channelLayersValue.isArray() || channelLayersValue.toArray().size() > 16))
        return fail(QStringLiteral("Lista de canais da cena inválida."));

    int totalLayers = 0;
    for (const QJsonValue &channelValue : channelLayersValue.toArray()) {
        if (!channelValue.isArray())
            return fail(QStringLiteral("Lista de camadas inválida."));
        totalLayers += channelValue.toArray().size();
        if (totalLayers > MaximumSynthLayers)
            return fail(QStringLiteral("A cena excede o limite de 240 instrumentos."));
        for (const QJsonValue &layerValue : channelValue.toArray()) {
            if (!layerValue.isObject())
                return fail(QStringLiteral("Camada de instrumento inválida."));
            const QJsonObject layer = layerValue.toObject();
            const QJsonValue font = layer.value(QStringLiteral("soundFont"));
            const QJsonValue path = layer.value(QStringLiteral("soundFontPath"));
            if ((!font.isUndefined() && !font.isString()) ||
                (!path.isUndefined() && !path.isString()) ||
                !isIntOrMissing(layer.value(QStringLiteral("bank")), 0, 16383) ||
                !isIntOrMissing(layer.value(QStringLiteral("program")), 0, 127) ||
                !isIntOrMissing(layer.value(QStringLiteral("lowKey")), 0, 127) ||
                !isIntOrMissing(layer.value(QStringLiteral("highKey")), 0, 127))
                return fail(QStringLiteral("Dados de camada legada inválidos."));
            if (layer.value(QStringLiteral("lowKey")).toInt(0) >
                layer.value(QStringLiteral("highKey")).toInt(127))
                return fail(QStringLiteral("Zona de teclado legada inválida."));
        }
    }
    return true;
}

void StudioController::applyScene(const QJsonObject &scene)
{
    setEffects(scene.value(QStringLiteral("reverb")).toBool(true),
               scene.value(QStringLiteral("chorus")).toBool(true));
    setMasterVolume(scene.value(QStringLiteral("masterVolume")).toDouble(m_masterVolume));
    // Cenas v0–v3 não armazenavam parâmetros detalhados: restaurar os defaults
    // nativos do FluidSynth 2.4.x, em vez de reaproveitar valores de outra cena.
    setReverbParameters(scene.value(QStringLiteral("reverbRoomSize")).toDouble(0.2),
                        scene.value(QStringLiteral("reverbDamping")).toDouble(0.0),
                        scene.value(QStringLiteral("reverbWidth")).toDouble(100.0),
                        scene.value(QStringLiteral("reverbLevel")).toDouble(0.9));
    setChorusParameters(scene.value(QStringLiteral("chorusVoices")).toInt(3),
                        scene.value(QStringLiteral("chorusLevel")).toDouble(0.6),
                        scene.value(QStringLiteral("chorusSpeed")).toDouble(0.2),
                        scene.value(QStringLiteral("chorusDepth")).toDouble(4.25),
                        scene.value(QStringLiteral("chorusType")).toInt(FLUID_CHORUS_MOD_SINE));

    const QJsonObject audioFx = scene.value(QStringLiteral("audioFx")).toObject();
    if (audioFx.isEmpty()) {
        // Cenas antigas não possuem rack DSP: restaurar os padrões de fábrica.
        m_audioFx.resetParameters();
        emit audioFxChanged();
    } else {
        for (auto it = audioFx.constBegin(); it != audioFx.constEnd(); ++it) {
            if (it.value().isBool())
                setAudioFxEnabled(it.key(), it.value().toBool());
            else if (it.value().isDouble())
                setAudioFxParameter(it.key(), it.value().toDouble());
        }
    }

    const int version = scene.value(QStringLiteral("version")).toInt(0);
    QVector<QJsonObject> trackObjects;

    if (version >= 3) {
        for (const QJsonValue &value : scene.value(QStringLiteral("tracks")).toArray())
            trackObjects.append(value.toObject());
    } else {
        const QJsonArray volumes = scene.value(QStringLiteral("volumes")).toArray();
        const QJsonArray pans = scene.value(QStringLiteral("pans")).toArray();
        const QJsonArray mutes = scene.value(QStringLiteral("mutes")).toArray();
        const QJsonArray solos = scene.value(QStringLiteral("solos")).toArray();
        const QJsonArray reverbSends = scene.value(QStringLiteral("reverbSends")).toArray();
        const QJsonArray chorusSends = scene.value(QStringLiteral("chorusSends")).toArray();
        const QJsonArray channelLayers = scene.value(QStringLiteral("channelLayers")).toArray();

        for (int channel = 0; channel < 16; ++channel) {
            QJsonObject track;
            track.insert(QStringLiteral("id"), channel);
            track.insert(QStringLiteral("name"), QStringLiteral("Faixa %1").arg(channel + 1));
            track.insert(QStringLiteral("midiChannel"), channel);
            track.insert(QStringLiteral("volume"), channel < volumes.size() ? volumes[channel].toDouble(0.8) : 0.8);
            track.insert(QStringLiteral("pan"), channel < pans.size() ? pans[channel].toDouble(0.5) : 0.5);
            track.insert(QStringLiteral("muted"), channel < mutes.size() ? mutes[channel].toBool() : false);
            track.insert(QStringLiteral("solo"), channel < solos.size() ? solos[channel].toBool() : false);
            track.insert(QStringLiteral("reverbSend"),
                          channel < reverbSends.size()
                              ? static_cast<int>(std::lround(reverbSends[channel].toDouble(40.0 / 127.0) * 127.0))
                              : 40);
            track.insert(QStringLiteral("chorusSend"),
                          channel < chorusSends.size()
                              ? static_cast<int>(std::lround(chorusSends[channel].toDouble(0.0) * 127.0))
                              : 0);

            QJsonArray migratedLayers;
            if (channel < channelLayers.size()) {
                for (const QJsonValue &oldLayerValue : channelLayers[channel].toArray()) {
                    QJsonObject oldLayer = oldLayerValue.toObject();
                    oldLayer.insert(QStringLiteral("volume"), 1.0);
                    oldLayer.insert(QStringLiteral("pan"), 0.5);
                    oldLayer.insert(QStringLiteral("muted"), false);
                    oldLayer.insert(QStringLiteral("solo"), false);
                    oldLayer.insert(QStringLiteral("reverbSend"), ReverbTrimNeutral);
                    oldLayer.insert(QStringLiteral("chorusSend"), 0);
                    migratedLayers.append(oldLayer);
                }
            }
            track.insert(QStringLiteral("layers"), migratedLayers);
            trackObjects.append(track);
        }
    }

    for (int i = 0; i < m_tracks.size(); ++i)
        silenceTrack(i);
    m_tracks.clear();
    m_nextTrackId = 0;

    for (const QJsonObject &trackObject : trackObjects) {
        Track track;
        track.id = trackObject.value(QStringLiteral("id")).toInt(m_nextTrackId);
        m_nextTrackId = std::max(m_nextTrackId, track.id + 1);
        track.name = trackObject.value(QStringLiteral("name")).toString(QStringLiteral("Faixa %1").arg(m_tracks.size() + 1));
        track.midiChannel = std::clamp(trackObject.value(QStringLiteral("midiChannel")).toInt(0), -1, 15);
        track.volume = std::clamp(trackObject.value(QStringLiteral("volume")).toDouble(0.8), 0.0, 1.0);
        track.pan = std::clamp(trackObject.value(QStringLiteral("pan")).toDouble(0.5), 0.0, 1.0);
        track.muted = trackObject.value(QStringLiteral("muted")).toBool(false);
        track.solo = trackObject.value(QStringLiteral("solo")).toBool(false);
        track.reverbSend = std::clamp(trackObject.value(QStringLiteral("reverbSend")).toInt(40), 0, 127);
        track.chorusSend = std::clamp(trackObject.value(QStringLiteral("chorusSend")).toInt(0), 0, 127);
        m_tracks.append(track);
        const int trackIndex = m_tracks.size() - 1;

        for (const QJsonValue &layerValue : trackObject.value(QStringLiteral("layers")).toArray()) {
            const QJsonObject layerObject = layerValue.toObject();
            const QString fontName = layerObject.value(QStringLiteral("soundFont")).toString();
            const QString fontPath = layerObject.value(QStringLiteral("soundFontPath")).toString();

            int fontIndex = m_soundFonts.indexOf(fontName);
            if (fontIndex < 0 && !fontPath.isEmpty() && QFile::exists(fontPath)) {
                loadSoundFont(fontPath);
                fontIndex = m_soundFontPaths.indexOf(QFileInfo(fontPath).canonicalFilePath());
            }
            if (fontIndex < 0 || fontIndex >= m_soundFontIds.size())
                continue;

            const int bank = layerObject.value(QStringLiteral("bank")).toInt(0);
            const int program = layerObject.value(QStringLiteral("program")).toInt(0);
            const int synthChannel = allocateSynthChannel();
            if (synthChannel < 0)
                break;

            const int fontId = m_soundFontIds.at(fontIndex);
            if (fluid_synth_program_select(m_synth, synthChannel, fontId, bank, program) != FLUID_OK)
                continue;

            InstrumentLayer layer;
            layer.synthChannel = synthChannel;
            layer.soundFontId = fontId;
            layer.bank = bank;
            layer.program = program;
            layer.volume = std::clamp(layerObject.value(QStringLiteral("volume")).toDouble(1.0), 0.0, 1.0);
            layer.pan = std::clamp(layerObject.value(QStringLiteral("pan")).toDouble(0.5), 0.0, 1.0);
            layer.muted = layerObject.value(QStringLiteral("muted")).toBool(false);
            layer.solo = layerObject.value(QStringLiteral("solo")).toBool(false);
            layer.lowKey = std::clamp(layerObject.value(QStringLiteral("lowKey")).toInt(0), 0, 127);
            layer.highKey = std::clamp(layerObject.value(QStringLiteral("highKey")).toInt(127), 0, 127);
            layer.reverbSend = std::clamp(layerObject.value(QStringLiteral("reverbSend")).toInt(ReverbTrimNeutral), 0, 127);
            layer.chorusSend = std::clamp(layerObject.value(QStringLiteral("chorusSend")).toInt(0), 0, 127);
            layer.ampAttackScale = std::clamp(layerObject.value(QStringLiteral("ampAttackScale")).toDouble(1.0), 0.125, 8.0);
            layer.ampDecayScale = std::clamp(layerObject.value(QStringLiteral("ampDecayScale")).toDouble(1.0), 0.125, 8.0);
            layer.ampSustainDb = std::clamp(layerObject.value(QStringLiteral("ampSustainDb")).toDouble(0.0), 0.0, 48.0);
            layer.ampReleaseScale = std::clamp(layerObject.value(QStringLiteral("ampReleaseScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterAttackScale = std::clamp(layerObject.value(QStringLiteral("filterAttackScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterDecayScale = std::clamp(layerObject.value(QStringLiteral("filterDecayScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterSustainPercent = std::clamp(layerObject.value(QStringLiteral("filterSustainPercent")).toDouble(100.0), 0.0, 100.0);
            layer.filterReleaseScale = std::clamp(layerObject.value(QStringLiteral("filterReleaseScale")).toDouble(1.0), 0.125, 8.0);
            layer.filterCutoffHz = std::clamp(layerObject.value(QStringLiteral("filterCutoffHz")).toDouble(20000.0), 20.0, 20000.0);
            layer.filterResonanceCb = std::clamp(layerObject.value(QStringLiteral("filterResonanceCb")).toDouble(0.0), 0.0, 960.0);
            layer.filterEnvAmountCents = std::clamp(layerObject.value(QStringLiteral("filterEnvAmountCents")).toDouble(0.0), -12000.0, 12000.0);
            layer.vibratoRateScale = std::clamp(layerObject.value(QStringLiteral("vibratoRateScale")).toDouble(1.0), 0.1, 10.0);
            layer.vibratoDepthCents = std::clamp(layerObject.value(QStringLiteral("vibratoDepthCents")).toDouble(0.0), 0.0, 1200.0);
            layer.transposeSemitones = std::clamp(layerObject.value(QStringLiteral("transposeSemitones")).toDouble(0.0), -24.0, 24.0);
            layer.fineTuneCents = std::clamp(layerObject.value(QStringLiteral("fineTuneCents")).toDouble(0.0), -100.0, 100.0);
            layer.soundFontName = fontName;
            layer.soundFontPath = m_soundFontPaths.value(fontIndex, fontPath);

            fluid_sfont_t *soundFont = fluid_synth_get_sfont_by_id(m_synth, fontId);
            if (soundFont) {
                fluid_preset_t *preset = fluid_sfont_get_preset(soundFont, bank, program);
                if (preset)
                    layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
            }
            if (layer.presetName.isEmpty())
                layer.presetName = QString("Programa %1").arg(program);
            m_tracks[trackIndex].layers.append(layer);
        }
    }

    // Solo permanece exclusivo também ao importar cenas externas.
    bool trackSoloAssigned = false;
    for (Track &track : m_tracks) {
        if (track.solo) {
            if (trackSoloAssigned)
                track.solo = false;
            else
                trackSoloAssigned = true;
        }

        // Solo de instrumento é exclusivo dentro de cada faixa, independentemente
        // de a própria faixa estar em solo global.
        bool layerSoloAssigned = false;
        for (InstrumentLayer &layer : track.layers) {
            if (!layer.solo)
                continue;
            if (layerSoloAssigned)
                layer.solo = false;
            else
                layerSoloAssigned = true;
        }
    }

    if (m_tracks.isEmpty()) {
        Track defaultTrack;
        defaultTrack.id = m_nextTrackId++;
        defaultTrack.name = QStringLiteral("Faixa 1");
        defaultTrack.midiChannel = 0;
        m_tracks.append(defaultTrack);
    }

    const QString activeFont = scene.value(QStringLiteral("soundFont")).toString();
    if (!activeFont.isEmpty() && m_soundFonts.contains(activeFont))
        activateSoundFont(activeFont);

    applyAllTrackMix();
}

bool StudioController::loadScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"), QStringLiteral("O nome informado não é válido."));
        return false;
    }

    QFile file(scenesDirectory() + "/" + safeName + ".json");
    if (!file.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), file.errorString());
        return false;
    }
    if (file.size() > 8 * 1024 * 1024) {
        reportError(QStringLiteral("Cena muito grande"), QStringLiteral("O limite para uma cena é de 8 MB."));
        return false;
    }

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Cena inválida"), error.errorString());
        return false;
    }

    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    if (!m_synth) {
        startEngine();
        if (!m_synth) {
            reportError(QStringLiteral("Falha ao carregar cena"),
                        QStringLiteral("Não foi possível iniciar o motor para restaurar os instrumentos."));
            return false;
        }
    }

    applyScene(document.object());
    qCInfo(lcStudioScenes) << "Cena carregada:" << safeName;
    setStatus("Cena carregada: " + safeName);
    return true;
}

bool StudioController::renameScene(const QString &oldName, const QString &newName)
{
    const QString safeOldName = oldName.trimmed();
    const QString safeNewName = newName.trimmed();
    if (!isValidSceneName(safeOldName) || !isValidSceneName(safeNewName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }
    if (safeOldName == safeNewName)
        return true;

    const QString oldPath = scenesDirectory() + "/" + safeOldName + ".json";
    const QString newPath = scenesDirectory() + "/" + safeNewName + ".json";
    if (!QFile::exists(oldPath)) {
        reportError(QStringLiteral("Cena não encontrada"), safeOldName);
        return false;
    }
    if (QFile::exists(newPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(safeNewName));
        return false;
    }
    if (!QFile::rename(oldPath, newPath)) {
        reportError(QStringLiteral("Falha ao renomear cena"),
                    QStringLiteral("Não foi possível renomear a cena selecionada."));
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena renomeada: %1").arg(safeNewName));
    return true;
}

bool StudioController::duplicateScene(const QString &sourceName, const QString &newName)
{
    const QString safeSourceName = sourceName.trimmed();
    const QString safeNewName = newName.trimmed();
    if (!isValidSceneName(safeSourceName) || !isValidSceneName(safeNewName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }

    QFile source(scenesDirectory() + "/" + safeSourceName + ".json");
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(contents, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Cena inválida"), parseError.errorString());
        return false;
    }
    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    const QString destinationPath = scenesDirectory() + "/" + safeNewName + ".json";
    if (QFile::exists(destinationPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(safeNewName));
        return false;
    }

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao duplicar cena"), destination.errorString());
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena duplicada: %1").arg(safeNewName));
    return true;
}

bool StudioController::exportScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"), safeName);
        return false;
    }

    QFile source(scenesDirectory() + "/" + safeName + ".json");
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();

    QString destinationPath = QFileDialog::getSaveFileName(
        nullptr, QStringLiteral("Exportar cena"),
        QDir::homePath() + "/" + safeName + ".json",
        QStringLiteral("Arquivos de cena (*.json)"));
    if (destinationPath.isEmpty())
        return false;
    if (QFileInfo(destinationPath).suffix().isEmpty())
        destinationPath += QStringLiteral(".json");

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao exportar cena"), destination.errorString());
        return false;
    }

    setStatus(QStringLiteral("Cena exportada: %1").arg(destinationPath));
    return true;
}

bool StudioController::importScene()
{
    const QString sourcePath = QFileDialog::getOpenFileName(
        nullptr, QStringLiteral("Importar cena"),
        QDir::homePath(),
        QStringLiteral("Arquivos de cena (*.json)"));
    if (sourcePath.isEmpty())
        return false;

    const QFileInfo sourceInfo(sourcePath);
    if (sourceInfo.size() > 8 * 1024 * 1024) {
        reportError(QStringLiteral("Arquivo de cena muito grande"),
                    QStringLiteral("O limite para importar uma cena é de 8 MB."));
        return false;
    }

    QFile source(sourcePath);
    if (!source.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Falha ao abrir arquivo de cena"), source.errorString());
        return false;
    }
    const QByteArray contents = source.readAll();
    QJsonParseError parseError;
    const QJsonDocument document = QJsonDocument::fromJson(contents, &parseError);
    if (parseError.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Arquivo de cena inválido"), parseError.errorString());
        return false;
    }

    QString validationError;
    if (!validateSceneObject(document.object(), &validationError)) {
        reportError(QStringLiteral("Cena incompatível"), validationError);
        return false;
    }

    const QString importedName = sourceInfo.completeBaseName();
    if (!isValidSceneName(importedName)) {
        reportError(QStringLiteral("Nome de arquivo inválido"),
                    QStringLiteral("Renomeie o arquivo para usar apenas letras sem acento, números, espaços, hífen ou sublinhado (até 64 caracteres)."));
        return false;
    }

    if (!QDir().mkpath(scenesDirectory())) {
        reportError(QStringLiteral("Falha ao importar cena"),
                    QStringLiteral("Não foi possível criar a pasta de cenas."));
        return false;
    }
    const QString destinationPath = scenesDirectory() + "/" + importedName + ".json";
    if (QFile::exists(destinationPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(importedName));
        return false;
    }

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly) ||
        destination.write(contents) != contents.size() || !destination.commit()) {
        reportError(QStringLiteral("Falha ao importar cena"), destination.errorString());
        return false;
    }
    emit scenesChanged();
    setStatus(QStringLiteral("Cena importada: %1").arg(importedName));
    return true;
}

void StudioController::saveScene(const QString &name)
{
    if (!m_synth) {
        setStatus("Ligue o motor antes de salvar uma cena");
        return;
    }

    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("Use de 1 a 64 caracteres: letras sem acento, números, espaços, hífen ou sublinhado."));
        return;
    }
    if (!QDir().mkpath(scenesDirectory())) {
        reportError(QStringLiteral("Falha ao salvar cena"),
                    QStringLiteral("Não foi possível criar a pasta de cenas."));
        return;
    }

    QSaveFile file(scenesDirectory() + "/" + safeName + ".json");
    if (!file.open(QIODevice::WriteOnly)) {
        reportError(QStringLiteral("Falha ao salvar cena"), file.errorString());
        return;
    }

    const QByteArray payload = QJsonDocument(captureScene()).toJson(QJsonDocument::Indented);
    if (file.write(payload) != payload.size() || !file.commit()) {
        reportError(QStringLiteral("Falha ao salvar cena"), file.errorString());
        return;
    }

    emit scenesChanged();
    qCInfo(lcStudioScenes) << "Cena salva:" << safeName;
    setStatus("Cena salva: " + safeName);
}

void StudioController::deleteScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("O nome informado não é válido."));
        return;
    }

    const QString path = scenesDirectory() + "/" + safeName + ".json";
    if (!QFile::remove(path)) {
        reportError(QStringLiteral("Falha ao excluir cena"),
                    QStringLiteral("Não foi possível excluir a cena selecionada."));
        return;
    }
    emit scenesChanged();
    setStatus("Cena removida: " + safeName);
}
