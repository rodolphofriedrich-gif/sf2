#include "StudioController.h"

#include <QApplication>
#include <QDir>
#include <QFile>
#include <QFileDialog>
#include <QFileInfo>
#include <QDateTime>
#include <QLoggingCategory>
#include <QRegularExpression>
#include <QSaveFile>
#include <QThread>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QStandardPaths>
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
// Intervalo de coalescência para atualizações do mixer (≈60 Hz).
constexpr int ChannelsChangedIntervalMs = 16;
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
                default: break; // Program Change não substitui as camadas escolhidas no mixer.
                }
            }, Qt::QueuedConnection);

    m_channelsChangedTimer = new QTimer(this);
    m_channelsChangedTimer->setSingleShot(true);
    m_channelsChangedTimer->setInterval(ChannelsChangedIntervalMs);
    connect(m_channelsChangedTimer, &QTimer::timeout,
            this, [this]() { emit channelsChanged(); });

    for (int i = 0; i < 16; ++i) {
        m_volumes[i] = 0.8;
        m_pans[i] = 0.5;
        m_reverbSends[i] = 40.0 / 127.0;
        m_chorusSends[i] = 0.0;
        m_mutes[i] = false;
        m_solos[i] = false;
        m_programs[i] = 0;
        m_channelSoundFontNames[i].clear();
        m_channelPresetNames[i].clear();
    }
}

StudioController::~StudioController()
{
    stopEngine();
}

void StudioController::scheduleChannelsChanged()
{
    if (m_channelsChangedTimer && !m_channelsChangedTimer->isActive())
        m_channelsChangedTimer->start();
}

QVariantList StudioController::channels() const
{
    QVariantList result;
    result.reserve(16);
    for (int i = 0; i < 16; ++i) {
        QVariantMap channel;
        channel.insert("volume", m_volumes[i]);
        channel.insert("pan", m_pans[i]);
        channel.insert("muted", m_mutes[i]);
        channel.insert("solo", m_solos[i]);
        channel.insert("program", m_programs[i]);
        channel.insert("soundFont", m_channelSoundFontNames[i]);
        channel.insert("preset", m_channelPresetNames[i]);
        channel.insert("layerCount", m_channelLayers[i].size());
        channel.insert("reverbSend", m_reverbSends[i]);
        channel.insert("chorusSend", m_chorusSends[i]);
        QVariantList layers;
        for (const auto &layer : m_channelLayers[i]) {
            QVariantMap item;
            item.insert("soundFont", layer.soundFontName);
            item.insert("preset", layer.presetName);
            item.insert("lowKey", layer.lowKey);
            item.insert("highKey", layer.highKey);
            layers.append(item);
        }
        channel.insert("layers", layers);
        result.append(channel);
    }
    return result;
}

int StudioController::allocateSynthChannel() const
{
    if (!m_synth)
        return -1;
    for (int candidate = 16; candidate < 256; ++candidate) {
        bool used = false;
        for (int logical = 0; logical < 16 && !used; ++logical)
            for (const auto &layer : m_channelLayers[logical])
                if (layer.synthChannel == candidate) { used = true; break; }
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
    // Recebe anúncios de criação, remoção e alteração de portas do ALSA Sequencer.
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
                m_midiChannelMap.insert(id, 0);

            QVariantMap item;
            item.insert("id", id);
            item.insert("name", clientName + " · " + portName);
            item.insert("connected", m_connectedMidiSources.contains(id));
            item.insert("channel", m_midiChannelMap.value(id, 0));
            devices.append(item);
        }
    }

    m_midiDevices = devices;
    for (auto it = m_connectedMidiSources.begin(); it != m_connectedMidiSources.end();) {
        if (!availableSources.contains(*it)) it = m_connectedMidiSources.erase(it);
        else ++it;
    }
    for (auto it = m_midiChannelMap.begin(); it != m_midiChannelMap.end();) {
        if (!availableSources.contains(it.key())) it = m_midiChannelMap.erase(it);
        else ++it;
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
    m_connectedMidiSources.remove(deviceId);
    refreshMidiDevices();
    setStatus("Controlador MIDI desconectado");
}

void StudioController::setMidiDeviceChannel(const QString &deviceId, int channel)
{
    if (channel < 0 || channel > 15 || !m_midiChannelMap.contains(deviceId))
        return;
    m_midiChannelMap.insert(deviceId, channel);
    refreshMidiDevices();
    setStatus(QString("Controlador direcionado ao canal MIDI %1").arg(channel + 1));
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
                        const int logicalChannel = m_midiChannelMap.value(source, 0);
                        if (m_channelLayers[logicalChannel].isEmpty()) {
                            fluid_synth_all_sounds_off(m_synth, logicalChannel);
                        } else {
                            for (const auto &layer : m_channelLayers[logicalChannel])
                                fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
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

        const int channel = m_midiChannelMap.value(sourceId, 0);
        switch (event->type) {
        case SND_SEQ_EVENT_NOTEON: {
            const int type = event->data.note.velocity == 0 ? MidiNoteOff : MidiNoteOn;
            recordMidiEvent(type, channel, event->data.note.note, event->data.note.velocity);
            emit midiEventReceived(type, channel, event->data.note.note, event->data.note.velocity);
            break;
        }
        case SND_SEQ_EVENT_NOTEOFF:
            recordMidiEvent(MidiNoteOff, channel, event->data.note.note, 0);
            emit midiEventReceived(MidiNoteOff, channel, event->data.note.note, 0);
            break;
        case SND_SEQ_EVENT_CONTROLLER:
            recordMidiEvent(MidiControlChange, channel, event->data.control.param,
                            event->data.control.value);
            emit midiEventReceived(MidiControlChange, channel,
                                   event->data.control.param, event->data.control.value);
            break;
        case SND_SEQ_EVENT_PITCHBEND:
            recordMidiEvent(MidiPitchBend, channel, event->data.control.value + 8192, 0);
            emit midiEventReceived(MidiPitchBend, channel,
                                   event->data.control.value + 8192, 0);
            break;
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
        reportError(QStringLiteral("Falha ao iniciar o motor"), QStringLiteral("Não foi possível criar as configurações do FluidSynth."));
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
        reportError(QStringLiteral("Falha ao iniciar o motor"), QStringLiteral("Não foi possível criar a instância do sintetizador."));
        emit engineRunningChanged();
        return;
    }

    m_audio = new_fluid_audio_driver(m_settings, m_synth);
    if (!m_audio) {
        delete_fluid_synth(m_synth);
        m_synth = nullptr;
        delete_fluid_settings(m_settings);
        m_settings = nullptr;
        reportError(QStringLiteral("Falha ao iniciar o áudio"), QStringLiteral("Não foi possível abrir o backend de áudio padrão."));
        emit engineRunningChanged();
        return;
    }

    fluid_synth_set_reverb_on(m_synth, m_reverb ? 1 : 0);
    fluid_synth_set_chorus_on(m_synth, m_chorus ? 1 : 0);

    m_midiInputRunning = openMidiInput();
    emit midiInputRunningChanged();

    for (int channel = 0; channel < 16; ++channel) {
        setChannelVolume(channel, m_volumes[channel]);
        setChannelPan(channel, m_pans[channel]);
        setChannelReverbSend(channel, m_reverbSends[channel]);
        setChannelChorusSend(channel, m_chorusSends[channel]);
    }

    qCInfo(lcStudioSynth) << "Motor FluidSynth iniciado:" << fluid_version_str();
    setStatus(QString("Motor ativo · FluidSynth %1 · MIDI %2")
                  .arg(QString::fromLatin1(fluid_version_str()))
                  .arg(m_midiInputRunning ? "ALSA habilitado" : "indisponível"));
    emit engineRunningChanged();
}

void StudioController::stopEngine()
{
    qCInfo(lcStudioSynth) << "Encerrando motor FluidSynth";
    closeMidiInput();
    if (m_synth) {
        // Stoppe vozes nos 256 canais FluidSynth antes de destruir o driver de áudio.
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
    for (int channel = 0; channel < 16; ++channel) {
        m_channelLayers[channel].clear();
        m_programs[channel] = 0;
        m_channelSoundFontNames[channel].clear();
        m_channelPresetNames[channel].clear();
    }
    scheduleChannelsChanged();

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
        reportError(QStringLiteral("Falha ao carregar SoundFont"), QStringLiteral("O FluidSynth não conseguiu carregar o arquivo selecionado."));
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

void StudioController::selectPreset(int channel, int presetIndex)
{
    selectPreset(channel, m_activeSoundFont, presetIndex);
}

void StudioController::selectPreset(int channel, const QString &soundFontName, int presetIndex)
{
    if (!m_synth || channel < 0 || channel > 15 || soundFontName.isEmpty()) {
        setStatus("Selecione um SoundFont e um canal MIDI válidos");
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

        const int bank = fluid_preset_get_banknum(preset);
        const int program = fluid_preset_get_num(preset);
        const int synthChannel = allocateSynthChannel();
        if (synthChannel < 0) {
            setStatus("Limite de camadas de instrumentos atingido (240)");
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
        layer.lowKey = 0;
        layer.highKey = 127;
        layer.soundFontName = soundFontName;
        layer.presetName = QString::fromUtf8(fluid_preset_get_name(preset));
        fluid_synth_cc(m_synth, synthChannel, 91, static_cast<int>(std::lround(m_reverbSends[channel] * 127.0)));
        fluid_synth_cc(m_synth, synthChannel, 93, static_cast<int>(std::lround(m_chorusSends[channel] * 127.0)));
        m_channelLayers[channel].append(layer);
        m_programs[channel] = program;
        QStringList names;
        QStringList fonts;
        for (const auto &item : m_channelLayers[channel]) {
            names.append(item.presetName);
            if (!fonts.contains(item.soundFontName))
                fonts.append(item.soundFontName);
        }
        m_channelSoundFontNames[channel] = fonts.join(" + ");
        m_channelPresetNames[channel] = names.join(" + ");
        setChannelVolume(channel, m_volumes[channel]);
        setChannelPan(channel, m_pans[channel]);
        scheduleChannelsChanged();
        setStatus(QString("%1 camada(s) atribuída(s) ao canal MIDI %2")
                      .arg(m_channelLayers[channel].size()).arg(channel + 1));
        return;
    }

    setStatus("Preset não encontrado no SoundFont selecionado");
}

void StudioController::setChannelVolume(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;

    m_volumes[channel] = std::clamp(value, 0.0, 1.0);
    scheduleChannelsChanged();
    if (!m_synth)
        return;

    const bool anySolo = std::any_of(
        std::begin(m_solos), std::end(m_solos),
        [](bool solo) { return solo; });

    const double effectiveGain =
        (m_mutes[channel] || (anySolo && !m_solos[channel]))
            ? 0.0
            : m_volumes[channel];

    const int midiVolume = static_cast<int>(std::lround(effectiveGain * 127.0));
    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_cc(m_synth, channel, 7, midiVolume);
    } else {
        for (const auto &layer : m_channelLayers[channel])
            fluid_synth_cc(m_synth, layer.synthChannel, 7, midiVolume);
    }
}

void StudioController::setMasterVolume(double value)
{
    m_masterVolume = std::clamp(value, 0.0, 1.0);
    if (m_synth)
        fluid_synth_set_gain(m_synth, static_cast<float>(m_masterVolume));
    emit masterVolumeChanged();
}

void StudioController::setChannelPan(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;

    m_pans[channel] = std::clamp(value, 0.0, 1.0);
    scheduleChannelsChanged();
    if (m_synth) {
        const int midiPan = static_cast<int>(std::lround(m_pans[channel] * 127.0));
        if (m_channelLayers[channel].isEmpty())
            fluid_synth_cc(m_synth, channel, 10, midiPan);
        else
            for (const auto &layer : m_channelLayers[channel])
                fluid_synth_cc(m_synth, layer.synthChannel, 10, midiPan);
    }
}

void StudioController::setChannelReverbSend(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;
    m_reverbSends[channel] = std::clamp(value, 0.0, 1.0);
    const int midiValue = static_cast<int>(std::lround(m_reverbSends[channel] * 127.0));
    if (m_synth) {
        if (m_channelLayers[channel].isEmpty())
            fluid_synth_cc(m_synth, channel, 91, midiValue);
        else
            for (const auto &layer : m_channelLayers[channel])
                fluid_synth_cc(m_synth, layer.synthChannel, 91, midiValue);
    }
    scheduleChannelsChanged();
}

void StudioController::setChannelChorusSend(int channel, double value)
{
    if (channel < 0 || channel > 15)
        return;
    m_chorusSends[channel] = std::clamp(value, 0.0, 1.0);
    const int midiValue = static_cast<int>(std::lround(m_chorusSends[channel] * 127.0));
    if (m_synth) {
        if (m_channelLayers[channel].isEmpty())
            fluid_synth_cc(m_synth, channel, 93, midiValue);
        else
            for (const auto &layer : m_channelLayers[channel])
                fluid_synth_cc(m_synth, layer.synthChannel, 93, midiValue);
    }
    scheduleChannelsChanged();
}

void StudioController::setChannelMute(int channel, bool muted)
{
    if (channel < 0 || channel > 15)
        return;

    m_mutes[channel] = muted;
    for (int i = 0; i < 16; ++i)
        setChannelVolume(i, m_volumes[i]);
}

void StudioController::setChannelSolo(int channel, bool solo)
{
    if (channel < 0 || channel > 15)
        return;

    if (solo) {
        for (int i = 0; i < 16; ++i)
            m_solos[i] = (i == channel);
    } else {
        m_solos[channel] = false;
    }
    for (int i = 0; i < 16; ++i)
        setChannelVolume(i, m_volumes[i]);
}

void StudioController::setLayerKeyRange(int channel, int layerIndex, int lowKey, int highKey)
{
    if (!m_synth || channel < 0 || channel > 15 ||
        layerIndex < 0 || layerIndex >= m_channelLayers[channel].size())
        return;
    if (lowKey < 0 || highKey > 127 || lowKey > highKey) {
        reportError(QStringLiteral("Zona de teclado inválida"),
                    QStringLiteral("A nota inicial deve ser menor ou igual à nota final, entre 0 e 127."));
        return;
    }
    auto &layer = m_channelLayers[channel][layerIndex];
    if (layer.lowKey == lowKey && layer.highKey == highKey)
        return;
    // Evita notas presas quando a zona é alterada com uma tecla pressionada.
    fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
    layer.lowKey = lowKey;
    layer.highKey = highKey;
    scheduleChannelsChanged();
    setStatus(QString("Zona da camada atualizada: %1–%2").arg(lowKey).arg(highKey));
}

void StudioController::removeChannelLayer(int channel, int layerIndex)
{
    if (!m_synth || channel < 0 || channel > 15 ||
        layerIndex < 0 || layerIndex >= m_channelLayers[channel].size())
        return;

    const int synthChannel = m_channelLayers[channel].at(layerIndex).synthChannel;
    fluid_synth_all_sounds_off(m_synth, synthChannel);
    m_channelLayers[channel].removeAt(layerIndex);

    QStringList names, fonts;
    for (const auto &layer : m_channelLayers[channel]) {
        names.append(layer.presetName);
        if (!fonts.contains(layer.soundFontName))
            fonts.append(layer.soundFontName);
    }
    m_channelPresetNames[channel] = names.join(" + ");
    m_channelSoundFontNames[channel] = fonts.join(" + ");
    m_programs[channel] = m_channelLayers[channel].isEmpty() ? 0 : m_channelLayers[channel].last().program;
    if (m_channelLayers[channel].isEmpty()) {
        setChannelVolume(channel, m_volumes[channel]);
        setChannelPan(channel, m_pans[channel]);
        setChannelReverbSend(channel, m_reverbSends[channel]);
        setChannelChorusSend(channel, m_chorusSends[channel]);
    }

    scheduleChannelsChanged();
    setStatus(QString("Camada removida do canal MIDI %1").arg(channel + 1));
}

void StudioController::noteOn(int channel, int key, int velocity)
{
    if (!m_synth || channel < 0 || channel > 15 || key < 0 || key > 127)
        return;

    const int v = std::clamp(velocity, 0, 127);
    if (v == 0) { noteOff(channel, key); return; }

    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_noteon(m_synth, channel, key, v);
        return;
    }
    for (const auto &layer : m_channelLayers[channel]) {
        if (key >= layer.lowKey && key <= layer.highKey)
            fluid_synth_noteon(m_synth, layer.synthChannel, key, v);
    }
}

void StudioController::noteOff(int channel, int key)
{
    if (!m_synth || channel < 0 || channel > 15 || key < 0 || key > 127)
        return;

    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_noteoff(m_synth, channel, key);
        return;
    }
    for (const auto &layer : m_channelLayers[channel]) {
        if (key >= layer.lowKey && key <= layer.highKey)
            fluid_synth_noteoff(m_synth, layer.synthChannel, key);
    }
}

void StudioController::controlChange(int channel, int controller, int value)
{
    if (!m_synth || channel < 0 || channel > 15 ||
        controller < 0 || controller > 127 || value < 0 || value > 127)
        return;

    // CC7 e CC10 passam pelo mixer para respeitar mute, solo e os valores exibidos.
    if (controller == 7) {
        setChannelVolume(channel, value / 127.0);
        return;
    }
    if (controller == 10) {
        setChannelPan(channel, value / 127.0);
        return;
    }
    if (controller == 91) {
        setChannelReverbSend(channel, value / 127.0);
        return;
    }
    if (controller == 93) {
        setChannelChorusSend(channel, value / 127.0);
        return;
    }

    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_cc(m_synth, channel, controller, value);
        return;
    }
    for (const auto &layer : m_channelLayers[channel])
        fluid_synth_cc(m_synth, layer.synthChannel, controller, value);
}

void StudioController::pitchBend(int channel, int value)
{
    if (!m_synth || channel < 0 || channel > 15 || value < 0 || value > 16383)
        return;

    if (m_channelLayers[channel].isEmpty()) {
        fluid_synth_pitch_bend(m_synth, channel, value);
        return;
    }
    for (const auto &layer : m_channelLayers[channel])
        fluid_synth_pitch_bend(m_synth, layer.synthChannel, value);
}

void StudioController::panic()
{
    if (!m_synth) {
        setStatus(QStringLiteral("O motor está desligado"));
        return;
    }
    for (int channel = 0; channel < 256; ++channel) {
        fluid_synth_all_sounds_off(m_synth, channel);
        fluid_synth_cc(m_synth, channel, 120, 0);
        fluid_synth_cc(m_synth, channel, 123, 0);
    }
    setStatus(QStringLiteral("Pânico MIDI: todas as notas interrompidas"));
}

void StudioController::setEffects(bool reverb, bool chorus)
{
    m_reverb = reverb;
    m_chorus = chorus;

    if (m_synth) {
        fluid_synth_set_reverb_on(m_synth, reverb ? 1 : 0);
        fluid_synth_set_chorus_on(m_synth, chorus ? 1 : 0);
    }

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
    scene["version"] = 2;
    scene["soundFont"] = m_activeSoundFont;
    scene["reverb"] = m_reverb;
    scene["chorus"] = m_chorus;
    scene["masterVolume"] = m_masterVolume;

    QJsonArray volumes;
    QJsonArray pans;
    QJsonArray mutes;
    QJsonArray solos;
    QJsonArray programs;
    QJsonArray reverbSends;
    QJsonArray chorusSends;
    QJsonArray channelLayers;

    for (int i = 0; i < 16; ++i) {
        volumes.append(m_volumes[i]);
        pans.append(m_pans[i]);
        mutes.append(m_mutes[i]);
        solos.append(m_solos[i]);
        programs.append(m_programs[i]);
        reverbSends.append(m_reverbSends[i]);
        chorusSends.append(m_chorusSends[i]);
        QJsonArray layers;
        for (const auto &layer : m_channelLayers[i]) {
            QJsonObject item;
            item["soundFont"] = layer.soundFontName;
            item["bank"] = layer.bank;
            item["program"] = layer.program;
            item["lowKey"] = layer.lowKey;
            item["highKey"] = layer.highKey;
            const int fontIndex = m_soundFonts.indexOf(layer.soundFontName);
            if (fontIndex >= 0 && fontIndex < m_soundFontPaths.size())
                item["soundFontPath"] = m_soundFontPaths.at(fontIndex);
            layers.append(item);
        }
        channelLayers.append(layers);
    }

    scene["channelLayers"] = channelLayers;
    scene["volumes"] = volumes;
    scene["pans"] = pans;
    scene["mutes"] = mutes;
    scene["solos"] = solos;
    scene["programs"] = programs;
    scene["reverbSends"] = reverbSends;
    scene["chorusSends"] = chorusSends;
    return scene;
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

void StudioController::applyScene(const QJsonObject &scene)
{
    setEffects(scene["reverb"].toBool(true), scene["chorus"].toBool(true));
    setMasterVolume(scene["masterVolume"].toDouble(m_masterVolume));

    const QJsonArray volumes = scene["volumes"].toArray();
    const QJsonArray pans = scene["pans"].toArray();
    const QJsonArray mutes = scene["mutes"].toArray();
    const QJsonArray solos = scene["solos"].toArray();
    const QJsonArray programs = scene["programs"].toArray();
    const QJsonArray savedLayers = scene["channelLayers"].toArray();

    // Limpa camadas existentes e recompõe a partir da cena.
    if (m_synth) {
        for (int i = 0; i < 16; ++i) {
            for (const auto &layer : m_channelLayers[i])
                fluid_synth_all_sounds_off(m_synth, layer.synthChannel);
            m_channelLayers[i].clear();
            m_channelPresetNames[i].clear();
            m_channelSoundFontNames[i].clear();
        }

        for (int i = 0; i < 16 && i < savedLayers.size(); ++i) {
            const QJsonArray layers = savedLayers[i].toArray();
            QStringList presetNames, fontNames;

            for (const QJsonValue &value : layers) {
                const QJsonObject item = value.toObject();
                const QString fontName = item["soundFont"].toString();

                // Localiza o SoundFont; se ausente, tenta recarregar pelo caminho salvo.
                int fontIndex = m_soundFonts.indexOf(fontName);
                if (fontIndex < 0) {
                    const QString fontPath = item["soundFontPath"].toString();
                    if (!fontPath.isEmpty() && QFile::exists(fontPath)) {
                        loadSoundFont(fontPath);
                        fontIndex = m_soundFonts.indexOf(fontName);
                    }
                }
                if (fontIndex < 0 || fontIndex >= m_soundFontIds.size())
                    continue;

                const int synthChannel = allocateSynthChannel();
                if (synthChannel < 0)
                    break;

                const int fontId = m_soundFontIds.at(fontIndex);
                const int bank = item["bank"].toInt();
                const int program = item["program"].toInt();
                if (fluid_synth_program_select(m_synth, synthChannel, fontId, bank, program) != FLUID_OK)
                    continue;

                InstrumentLayer layer;
                layer.synthChannel = synthChannel;
                layer.soundFontId = fontId;
                layer.bank = bank;
                layer.program = program;
                layer.lowKey = std::clamp(item.value(QStringLiteral("lowKey")).toInt(0), 0, 127);
                layer.highKey = std::clamp(item.value(QStringLiteral("highKey")).toInt(127), 0, 127);
                if (layer.lowKey > layer.highKey)
                    continue;
                layer.soundFontName = fontName;

                fluid_sfont_t *sf = fluid_synth_get_sfont_by_id(m_synth, fontId);
                if (sf) {
                    fluid_preset_t *pr = fluid_sfont_get_preset(sf, bank, program);
                    if (pr)
                        layer.presetName = QString::fromUtf8(fluid_preset_get_name(pr));
                }
                if (layer.presetName.isEmpty())
                    layer.presetName = QString("Programa %1").arg(program);

                m_channelLayers[i].append(layer);
                presetNames.append(layer.presetName);
                if (!fontNames.contains(fontName))
                    fontNames.append(fontName);
            }
            m_channelPresetNames[i] = presetNames.join(" + ");
            m_channelSoundFontNames[i] = fontNames.join(" + ");
        }
    }

    for (int i = 0; i < 16; ++i) {
        if (i < volumes.size())
            m_volumes[i] = std::clamp(volumes[i].toDouble(0.8), 0.0, 1.0);
        if (i < pans.size())
            m_pans[i] = std::clamp(pans[i].toDouble(0.5), 0.0, 1.0);
        if (i < mutes.size())
            m_mutes[i] = mutes[i].toBool();
        if (i < solos.size())
            m_solos[i] = solos[i].toBool();
        if (i < programs.size())
            m_programs[i] = programs[i].toInt();
        // Scenes without effect-send fields (schemas 0 and 1) use GM defaults.
        m_reverbSends[i] = 40.0 / 127.0;
        m_chorusSends[i] = 0.0;
        const QJsonArray savedReverbSends = scene.value(QStringLiteral("reverbSends")).toArray();
        const QJsonArray savedChorusSends = scene.value(QStringLiteral("chorusSends")).toArray();
        if (i < savedReverbSends.size())
            m_reverbSends[i] = std::clamp(savedReverbSends[i].toDouble(40.0 / 127.0), 0.0, 1.0);
        if (i < savedChorusSends.size())
            m_chorusSends[i] = std::clamp(savedChorusSends[i].toDouble(0.0), 0.0, 1.0);
    }

    // Garante solo exclusivo (primeiro canal solo vence).
    bool soloAlreadyAssigned = false;
    for (int i = 0; i < 16; ++i) {
        if (m_solos[i]) {
            if (soloAlreadyAssigned)
                m_solos[i] = false;
            else
                soloAlreadyAssigned = true;
        }
    }

    for (int i = 0; i < 16; ++i) {
        setChannelVolume(i, m_volumes[i]);
        setChannelPan(i, m_pans[i]);
        setChannelReverbSend(i, m_reverbSends[i]);
        setChannelChorusSend(i, m_chorusSends[i]);
    }

    // Restaura SoundFont ativo para exibição na SoundFontsPage.
    const QString savedActiveFont = scene["soundFont"].toString();
    if (!savedActiveFont.isEmpty() && m_soundFonts.contains(savedActiveFont))
        activateSoundFont(savedActiveFont);

    scheduleChannelsChanged();
}

bool StudioController::loadScene(const QString &name)
{
    const QString safeName = name.trimmed();
    if (!isValidSceneName(safeName)) {
        reportError(QStringLiteral("Nome de cena inválido"),
                    QStringLiteral("O nome informado não é válido."));
        return false;
    }

    QFile file(scenesDirectory() + "/" + safeName + ".json");
    if (!file.open(QIODevice::ReadOnly)) {
        reportError(QStringLiteral("Cena não encontrada"), file.errorString());
        return false;
    }

    QJsonParseError error;
    const QJsonDocument document = QJsonDocument::fromJson(file.readAll(), &error);
    if (error.error != QJsonParseError::NoError || !document.isObject()) {
        reportError(QStringLiteral("Cena inválida"), error.errorString());
        return false;
    }

    const QJsonObject scene = document.object();
    const QJsonValue versionValue = scene.value(QStringLiteral("version"));
    // Schema 0: cenas antigas sem version; schema 1: mixer e camadas; schema 2: key zones e sends.
    const int schemaVersion = versionValue.isUndefined() ? 0 : versionValue.toInt(-1);
    auto numericArrayIsValid = [&scene](const QString &key, double minimum, double maximum,
                                         bool requireInteger = false) {
        const QJsonValue value = scene.value(key);
        if (value.isUndefined())
            return true;
        if (!value.isArray() || value.toArray().size() > 16)
            return false;
        for (const QJsonValue &entry : value.toArray()) {
            if (!entry.isDouble())
                return false;
            const double number = entry.toDouble();
            if (number < minimum || number > maximum ||
                (requireInteger && std::floor(number) != number))
                return false;
        }
        return true;
    };
    auto booleanArrayIsValid = [&scene](const QString &key) {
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
    const QJsonValue savedMasterVolume = scene.value(QStringLiteral("masterVolume"));
    const QJsonValue savedReverb = scene.value(QStringLiteral("reverb"));
    const QJsonValue savedChorus = scene.value(QStringLiteral("chorus"));
    const QJsonValue savedActiveSoundFont = scene.value(QStringLiteral("soundFont"));
    const bool metadataValid =
        (savedMasterVolume.isUndefined() ||
         (savedMasterVolume.isDouble() && savedMasterVolume.toDouble() >= 0.0 &&
          savedMasterVolume.toDouble() <= 1.0)) &&
        (savedReverb.isUndefined() || savedReverb.isBool()) &&
        (savedChorus.isUndefined() || savedChorus.isBool()) &&
        (savedActiveSoundFont.isUndefined() || savedActiveSoundFont.isString());
    const bool arraysValid =
        numericArrayIsValid(QStringLiteral("volumes"), 0.0, 1.0) &&
        numericArrayIsValid(QStringLiteral("pans"), 0.0, 1.0) &&
        booleanArrayIsValid(QStringLiteral("mutes")) &&
        booleanArrayIsValid(QStringLiteral("solos")) &&
        numericArrayIsValid(QStringLiteral("programs"), 0.0, 127.0, true) &&
        numericArrayIsValid(QStringLiteral("reverbSends"), 0.0, 1.0) &&
        numericArrayIsValid(QStringLiteral("chorusSends"), 0.0, 1.0) &&
        (scene.value(QStringLiteral("channelLayers")).isUndefined() ||
         (scene.value(QStringLiteral("channelLayers")).isArray() &&
          scene.value(QStringLiteral("channelLayers")).toArray().size() <= 16));

    bool layersValid = true;
    int totalLayerCount = 0;
    const QJsonArray layerChannels = scene.value(QStringLiteral("channelLayers")).toArray();
    for (const QJsonValue &channelValue : layerChannels) {
        if (!channelValue.isArray()) {
            layersValid = false;
            break;
        }
        const QJsonArray channelLayers = channelValue.toArray();
        totalLayerCount += channelLayers.size();
        if (channelLayers.size() > 240 || totalLayerCount > 240) {
            layersValid = false;
            break;
        }
        for (const QJsonValue &layerValue : channelLayers) {
            if (!layerValue.isObject()) {
                layersValid = false;
                break;
            }
            const QJsonObject layer = layerValue.toObject();
            const QJsonValue font = layer.value(QStringLiteral("soundFont"));
            const QJsonValue bank = layer.value(QStringLiteral("bank"));
            const QJsonValue program = layer.value(QStringLiteral("program"));
            const QJsonValue path = layer.value(QStringLiteral("soundFontPath"));
            const QJsonValue lowKey = layer.value(QStringLiteral("lowKey"));
            const QJsonValue highKey = layer.value(QStringLiteral("highKey"));
            const int low = lowKey.isUndefined() ? 0 : lowKey.toInt(-1);
            const int high = highKey.isUndefined() ? 127 : highKey.toInt(-1);
            const bool bankValid = bank.isUndefined() ||
                (bank.isDouble() && bank.toDouble() >= 0.0 && bank.toDouble() <= 16383.0 &&
                 std::floor(bank.toDouble()) == bank.toDouble());
            const bool programValid = program.isUndefined() ||
                (program.isDouble() && program.toDouble() >= 0.0 && program.toDouble() <= 127.0 &&
                 std::floor(program.toDouble()) == program.toDouble());
            if ((!font.isUndefined() && !font.isString()) ||
                !bankValid || !programValid ||
                (!path.isUndefined() && !path.isString()) ||
                low < 0 || low > 127 || high < 0 || high > 127 || low > high) {
                layersValid = false;
                break;
            }
        }
        if (!layersValid)
            break;
    }

    if (schemaVersion < 0 || schemaVersion > 2 || !metadataValid || !arraysValid || !layersValid) {
        reportError(QStringLiteral("Cena incompatível"),
                    QStringLiteral("O arquivo contém uma versão ou estrutura de cena não suportada."));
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

    applyScene(scene);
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

    const QString destinationPath = scenesDirectory() + "/" + safeNewName + ".json";
    if (QFile::exists(destinationPath)) {
        reportError(QStringLiteral("Cena já existe"),
                    QStringLiteral("Já existe uma cena com o nome %1.").arg(safeNewName));
        return false;
    }

    QSaveFile destination(destinationPath);
    if (!destination.open(QIODevice::WriteOnly)) {
        reportError(QStringLiteral("Falha ao duplicar cena"), destination.errorString());
        return false;
    }
    if (destination.write(contents) != contents.size() || !destination.commit()) {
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
        destination.write(contents) != contents.size() ||
        !destination.commit()) {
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

    const QJsonValue versionValue = document.object().value(QStringLiteral("version"));
    const int version = versionValue.isUndefined() ? 0 : versionValue.toInt(-1);
    if (version < 0 || version > 2) {
        reportError(QStringLiteral("Versão de cena não suportada"),
                    QStringLiteral("Este arquivo foi criado por uma versão incompatível do aplicativo."));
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
        destination.write(contents) != contents.size() ||
        !destination.commit()) {
        reportError(QStringLiteral("Falha ao importar cena"), destination.errorString());
        return false;
    }

    emit scenesChanged();
    setStatus(QStringLiteral("Cena importada: %1").arg(importedName));
    return true;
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
