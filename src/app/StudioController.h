#pragma once

#include <QObject>
#include <QStringList>
#include <QList>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>
#include <QJsonObject>
#include <QHash>
#include <QSet>
#include <alsa/asoundlib.h>
#include <fluidsynth.h>
#include "../audio/AudioFxProcessor.h"

class QTimer;

class StudioController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(QString lastInspectorModule READ lastInspectorModule NOTIFY sessionUiStateChanged)
    Q_PROPERTY(int lastSelectedTrackIndex READ lastSelectedTrackIndex NOTIFY sessionUiStateChanged)
    Q_PROPERTY(int lastSelectedLayerIndex READ lastSelectedLayerIndex NOTIFY sessionUiStateChanged)
    Q_PROPERTY(bool engineRunning READ engineRunning NOTIFY engineRunningChanged)
    Q_PROPERTY(bool midiInputRunning READ midiInputRunning NOTIFY midiInputRunningChanged)
    Q_PROPERTY(QVariantList midiDevices READ midiDevices NOTIFY midiDevicesChanged)
    Q_PROPERTY(QVariantList recentMidiEvents READ recentMidiEvents NOTIFY recentMidiEventsChanged)
    Q_PROPERTY(QStringList soundFonts READ soundFonts NOTIFY soundFontsChanged)
    Q_PROPERTY(QStringList presets READ presets NOTIFY presetsChanged)
    Q_PROPERTY(QStringList scenes READ scenes NOTIFY scenesChanged)
    Q_PROPERTY(QString activeSoundFont READ activeSoundFont NOTIFY soundFontsChanged)
    Q_PROPERTY(bool reverbEnabled READ reverbEnabled NOTIFY effectsChanged)
    Q_PROPERTY(bool chorusEnabled READ chorusEnabled NOTIFY effectsChanged)
    Q_PROPERTY(double reverbRoomSize READ reverbRoomSize NOTIFY effectsChanged)
    Q_PROPERTY(double reverbDamping READ reverbDamping NOTIFY effectsChanged)
    Q_PROPERTY(double reverbWidth READ reverbWidth NOTIFY effectsChanged)
    Q_PROPERTY(double reverbLevel READ reverbLevel NOTIFY effectsChanged)
    Q_PROPERTY(int chorusVoices READ chorusVoices NOTIFY effectsChanged)
    Q_PROPERTY(double chorusLevel READ chorusLevel NOTIFY effectsChanged)
    Q_PROPERTY(double chorusSpeed READ chorusSpeed NOTIFY effectsChanged)
    Q_PROPERTY(double chorusDepth READ chorusDepth NOTIFY effectsChanged)
    Q_PROPERTY(int chorusType READ chorusType NOTIFY effectsChanged)
    Q_PROPERTY(double masterVolume READ masterVolume NOTIFY masterVolumeChanged)
    Q_PROPERTY(QVariantMap audioFxParameters READ audioFxParameters NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxPeakDb READ audioFxPeakDb NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxRmsDb READ audioFxRmsDb NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxPeakLeftDb READ audioFxPeakLeftDb NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxPeakRightDb READ audioFxPeakRightDb NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxRmsLeftDb READ audioFxRmsLeftDb NOTIFY audioFxChanged)
    Q_PROPERTY(double audioFxRmsRightDb READ audioFxRmsRightDb NOTIFY audioFxChanged)
    Q_PROPERTY(QVariantList tracks READ tracks NOTIFY tracksChanged)

public:
    explicit StudioController(QObject *parent = nullptr);
    ~StudioController() override;

    QString status() const { return m_status; }
    QString lastInspectorModule() const { return m_lastInspectorModule; }
    int lastSelectedTrackIndex() const { return m_lastSelectedTrackIndex; }
    int lastSelectedLayerIndex() const { return m_lastSelectedLayerIndex; }
    bool engineRunning() const { return m_synth != nullptr; }
    bool midiInputRunning() const { return m_midiInputRunning; }
    QStringList soundFonts() const { return m_soundFonts; }
    QStringList presets() const { return m_presets; }
    QStringList scenes() const;
    QString activeSoundFont() const { return m_activeSoundFont; }
    bool reverbEnabled() const { return m_reverb; }
    bool chorusEnabled() const { return m_chorus; }
    double reverbRoomSize() const { return m_reverbRoomSize; }
    double reverbDamping() const { return m_reverbDamping; }
    double reverbWidth() const { return m_reverbWidth; }
    double reverbLevel() const { return m_reverbLevel; }
    int chorusVoices() const { return m_chorusVoices; }
    double chorusLevel() const { return m_chorusLevel; }
    double chorusSpeed() const { return m_chorusSpeed; }
    double chorusDepth() const { return m_chorusDepth; }
    int chorusType() const { return m_chorusType; }
    double masterVolume() const { return m_masterVolume; }
    QVariantMap audioFxParameters() const { return m_audioFx.parameters(); }
    double audioFxPeakDb() const { return m_audioFx.peakDb(); }
    double audioFxRmsDb() const { return m_audioFx.rmsDb(); }
    double audioFxPeakLeftDb() const { return m_audioFx.peakLeftDb(); }
    double audioFxPeakRightDb() const { return m_audioFx.peakRightDb(); }
    double audioFxRmsLeftDb() const { return m_audioFx.rmsLeftDb(); }
    double audioFxRmsRightDb() const { return m_audioFx.rmsRightDb(); }
    QVariantList tracks() const;
    QVariantList midiDevices() const { return m_midiDevices; }
    QVariantList recentMidiEvents() const { return m_recentMidiEvents; }

    Q_INVOKABLE void startEngine();
    Q_INVOKABLE bool restoreLastSession();
    Q_INVOKABLE void saveUiState(const QString &module, int trackIndex, int layerIndex);
    Q_INVOKABLE void stopEngine();
    Q_INVOKABLE void refreshMidiDevices();
    Q_INVOKABLE void connectMidiDevice(const QString &deviceId);
    Q_INVOKABLE void disconnectMidiDevice(const QString &deviceId);
    // -1 segue o canal enviado pelo controlador; 0..15 força um canal de destino.
    Q_INVOKABLE void setMidiDeviceChannel(const QString &deviceId, int channel);

    Q_INVOKABLE void chooseSoundFont();
    Q_INVOKABLE bool loadSoundFont(const QString &path);
    Q_INVOKABLE void activateSoundFont(const QString &name);
    Q_INVOKABLE QStringList presetsForSoundFont(const QString &name) const;
    Q_INVOKABLE void selectPreset(int trackIndex, int presetIndex);
    Q_INVOKABLE void selectPreset(int trackIndex, const QString &soundFontName, int presetIndex);
    Q_INVOKABLE void replaceLayerPreset(int trackIndex, int layerIndex, const QString &soundFontName, int presetIndex);

    Q_INVOKABLE int addTrack();
    Q_INVOKABLE void removeTrack(int trackIndex);
    Q_INVOKABLE void duplicateTrack(int trackIndex);
    Q_INVOKABLE void setTrackName(int trackIndex, const QString &name);
    Q_INVOKABLE void setTrackMidiChannel(int trackIndex, int midiChannel);
    Q_INVOKABLE void setTrackVolume(int trackIndex, double value);
    Q_INVOKABLE void setTrackPan(int trackIndex, double value);
    Q_INVOKABLE void setTrackMute(int trackIndex, bool muted);
    Q_INVOKABLE void setTrackSolo(int trackIndex, bool solo);
    Q_INVOKABLE void setTrackReverbSend(int trackIndex, int value);
    Q_INVOKABLE void setTrackChorusSend(int trackIndex, int value);
    Q_INVOKABLE void panicTrack(int trackIndex);
    Q_INVOKABLE void resetMixer();
    Q_INVOKABLE void resetLayerParameters(int trackIndex, int layerIndex);
    Q_INVOKABLE void resetLayerEnvelope(int trackIndex, int layerIndex);
    Q_INVOKABLE void resetLayerFilter(int trackIndex, int layerIndex);
    Q_INVOKABLE void resetLayerLfo(int trackIndex, int layerIndex);

    Q_INVOKABLE void removeLayer(int trackIndex, int layerIndex);
    Q_INVOKABLE void setLayerVolume(int trackIndex, int layerIndex, double value);
    Q_INVOKABLE void setLayerPan(int trackIndex, int layerIndex, double value);
    Q_INVOKABLE void setLayerMute(int trackIndex, int layerIndex, bool muted);
    Q_INVOKABLE void setLayerSolo(int trackIndex, int layerIndex, bool solo);
    Q_INVOKABLE void setLayerKeyRange(int trackIndex, int layerIndex, int lowKey, int highKey);
    // Reverb usa 64 como trim neutro; Chorus usa 0 como offset neutro.
    Q_INVOKABLE void setLayerReverbSend(int trackIndex, int layerIndex, int value);
    Q_INVOKABLE void setLayerChorusSend(int trackIndex, int layerIndex, int value);
    Q_INVOKABLE void setLayerSynthesisParameter(int trackIndex, int layerIndex,
                                                const QString &parameter, double value);
    Q_INVOKABLE void testLayer(int trackIndex, int layerIndex);

    Q_INVOKABLE void noteOn(int midiChannel, int key, int velocity);
    Q_INVOKABLE void noteOff(int midiChannel, int key);
    Q_INVOKABLE void controlChange(int midiChannel, int controller, int value);
    Q_INVOKABLE void pitchBend(int midiChannel, int value);
    Q_INVOKABLE void channelPressure(int midiChannel, int value);
    Q_INVOKABLE void keyPressure(int midiChannel, int key, int value);
    Q_INVOKABLE void panic();
    Q_INVOKABLE void reportError(const QString &title, const QString &message);
    static bool isValidSceneName(const QString &name);
    static bool validateSceneObject(const QJsonObject &scene, QString *errorMessage = nullptr);
    Q_INVOKABLE void setMasterVolume(double value);
    Q_INVOKABLE void setAudioFxParameter(const QString &name, double value);
    Q_INVOKABLE void setAudioFxEnabled(const QString &name, bool enabled);
    Q_INVOKABLE void setEffects(bool reverb, bool chorus);
    Q_INVOKABLE void resetEffects();
    Q_INVOKABLE void resetAudioFx();
    Q_INVOKABLE void resetMidiRouting();
    Q_INVOKABLE void setReverbParameters(double roomSize, double damping,
                                         double width, double level);
    Q_INVOKABLE void setChorusParameters(int voices, double level, double speed,
                                         double depth, int type);

    Q_INVOKABLE void saveScene(const QString &name);
    Q_INVOKABLE bool loadScene(const QString &name);
    Q_INVOKABLE bool renameScene(const QString &oldName, const QString &newName);
    Q_INVOKABLE bool duplicateScene(const QString &sourceName, const QString &newName);
    Q_INVOKABLE bool exportScene(const QString &name);
    Q_INVOKABLE bool importScene();
    Q_INVOKABLE void deleteScene(const QString &name);

signals:
    void statusChanged();
    void engineRunningChanged();
    void midiInputRunningChanged();
    void midiDevicesChanged();
    void midiEventReceived(int type, int channel, int data1, int data2);
    void recentMidiEventsChanged();
    void errorOccurred(const QString &title, const QString &message);
    void soundFontsChanged();
    void presetsChanged();
    void scenesChanged();
    void effectsChanged();
    void masterVolumeChanged();
    void audioFxChanged();
    void tracksChanged();
    void sessionUiStateChanged();

private:
    struct InstrumentLayer {
        int synthChannel = -1;
        int soundFontId = -1;
        int bank = 0;
        int program = 0;
        double volume = 1.0;
        double pan = 0.5;
        bool muted = false;
        bool solo = false;
        int lowKey = 0;
        int highKey = 127;
        int reverbSend = 64; // 64 = posição neutra do trim da faixa
        int chorusSend = 0;  // 0 = nenhum offset adicional
        double ampAttackScale = 1.0;
        double ampDecayScale = 1.0;
        double ampSustainDb = 0.0;
        double ampReleaseScale = 1.0;
        double filterAttackScale = 1.0;
        double filterDecayScale = 1.0;
        double filterSustainPercent = 100.0;
        double filterReleaseScale = 1.0;
        double filterCutoffHz = 20000.0;
        double filterResonanceCb = 0.0;
        double filterEnvAmountCents = 0.0;
        double vibratoRateScale = 1.0;
        double vibratoDepthCents = 0.0;
        double transposeSemitones = 0.0;
        double fineTuneCents = 0.0;
        QString soundFontName;
        QString soundFontPath;
        QString presetName;
    };

    struct Track {
        int id = -1;
        QString name;
        int midiChannel = 0; // -1 = todos os canais MIDI
        double volume = 0.8;
        double pan = 0.5;
        bool muted = false;
        bool solo = false;
        int reverbSend = 40;
        int chorusSend = 0;
        QVector<InstrumentLayer> layers;
    };

    static constexpr int InitialTrackCount = 8;
    static constexpr int MaximumTrackCount = 16;
    static constexpr int MaximumSynthLayers = 240;

    bool openMidiInput();
    void closeMidiInput();
    void pollMidiInput();
    int allocateSynthChannel() const;
    void scheduleTracksChanged();
    void scheduleSessionSave();
    void saveLastSession();
    QJsonObject captureLastSession() const;
    void restoreSessionDocument(const QJsonObject &session);
    QString lastSessionFilePath() const;
    bool validTrackIndex(int trackIndex) const;
    bool validLayerIndex(int trackIndex, int layerIndex) const;
    QString uniqueTrackName(const QString &baseName, int ignoreTrackIndex = -1) const;
    bool trackReceivesMidi(const Track &track, int midiChannel) const;
    bool trackIsAudible(int trackIndex) const;
    bool layerIsAudible(int trackIndex, int layerIndex) const;
    void applyTrackMix(int trackIndex);
    void applyLayerSynthesis(const InstrumentLayer &layer);
    void applyAllTrackMix();
    void applyEffectParameters();
    void silenceTrack(int trackIndex);
    void setStatus(const QString &message);
    void recordMidiEvent(int type, int channel, int data1, int data2);
    void refreshPresets();
    QString scenesDirectory() const;
    QJsonObject captureScene() const;
    void applyScene(const QJsonObject &scene);

    fluid_settings_t *m_settings = nullptr;
    fluid_synth_t *m_synth = nullptr;
    fluid_audio_driver_t *m_audio = nullptr;
    snd_seq_t *m_alsaSeq = nullptr;
    int m_alsaPort = -1;
    QTimer *m_midiPollTimer = nullptr;
    QTimer *m_tracksChangedTimer = nullptr;
    QTimer *m_audioMeterTimer = nullptr;
    QTimer *m_sessionSaveTimer = nullptr;
    AudioFxProcessor m_audioFx;
    QVariantList m_midiDevices;
    QVariantList m_recentMidiEvents;
    QHash<QString, int> m_midiChannelMap;
    QSet<QString> m_connectedMidiSources;
    bool m_midiInputRunning = false;
    int m_soundFontId = -1;
    QString m_status = QStringLiteral("Motor parado");
    QStringList m_soundFonts;
    QStringList m_soundFontPaths;
    QList<int> m_soundFontIds;
    QStringList m_presets;
    QString m_activeSoundFont;
    QString m_lastInspectorModule = QStringLiteral("Instrumento & Timbre");
    int m_lastSelectedTrackIndex = 0;
    int m_lastSelectedLayerIndex = 0;
    QJsonObject m_pendingSessionDocument;
    bool m_hasPendingSession = false;
    bool m_restoringSession = false;
    bool m_reverb = true;
    bool m_chorus = true;
    double m_reverbRoomSize = 0.2;
    double m_reverbDamping = 0.0;
    double m_reverbWidth = 100.0;
    double m_reverbLevel = 0.9;
    int m_chorusVoices = 3;
    double m_chorusLevel = 0.6;
    double m_chorusSpeed = 0.2;
    double m_chorusDepth = 4.25;
    int m_chorusType = FLUID_CHORUS_MOD_SINE;
    double m_masterVolume = 0.7;
    QVector<Track> m_tracks;
    int m_nextTrackId = 0;
};

