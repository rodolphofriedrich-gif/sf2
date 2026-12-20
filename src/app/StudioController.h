#pragma once

#include <QObject>
#include <QStringList>
#include <QList>
#include <QVariantList>
#include <QVariantMap>
#include <QVector>
#include <QJsonObject>
#include <fluidsynth.h>

class StudioController final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString status READ status NOTIFY statusChanged)
    Q_PROPERTY(bool engineRunning READ engineRunning NOTIFY engineRunningChanged)
    Q_PROPERTY(bool midiInputRunning READ midiInputRunning NOTIFY midiInputRunningChanged)
    Q_PROPERTY(QStringList soundFonts READ soundFonts NOTIFY soundFontsChanged)
    Q_PROPERTY(QStringList presets READ presets NOTIFY presetsChanged)
    Q_PROPERTY(QStringList scenes READ scenes NOTIFY scenesChanged)
    Q_PROPERTY(QString activeSoundFont READ activeSoundFont NOTIFY soundFontsChanged)
    Q_PROPERTY(bool reverbEnabled READ reverbEnabled NOTIFY effectsChanged)
    Q_PROPERTY(bool chorusEnabled READ chorusEnabled NOTIFY effectsChanged)
    Q_PROPERTY(double masterVolume READ masterVolume NOTIFY masterVolumeChanged)
    Q_PROPERTY(QVariantList channels READ channels NOTIFY channelsChanged)
public:
    explicit StudioController(QObject *parent = nullptr);
    ~StudioController() override;

    QString status() const { return m_status; }
    bool engineRunning() const { return m_synth != nullptr; }
    bool midiInputRunning() const { return m_midiInputRunning; }
    QStringList soundFonts() const { return m_soundFonts; }
    QStringList presets() const { return m_presets; }
    QStringList scenes() const;
    QString activeSoundFont() const { return m_activeSoundFont; }
    bool reverbEnabled() const { return m_reverb; }
    bool chorusEnabled() const { return m_chorus; }
    double masterVolume() const { return m_masterVolume; }
    QVariantList channels() const;

    Q_INVOKABLE void startEngine();
    Q_INVOKABLE void stopEngine();
    Q_INVOKABLE void chooseSoundFont();
    Q_INVOKABLE bool loadSoundFont(const QString &path);
    Q_INVOKABLE void activateSoundFont(const QString &name);
    Q_INVOKABLE QStringList presetsForSoundFont(const QString &name) const;
    Q_INVOKABLE void selectPreset(int channel, int presetIndex);
    Q_INVOKABLE void selectPreset(int channel, const QString &soundFontName, int presetIndex);
    Q_INVOKABLE void removeChannelLayer(int channel, int layerIndex);
    Q_INVOKABLE void noteOn(int channel, int key, int velocity);
    Q_INVOKABLE void noteOff(int channel, int key);
    Q_INVOKABLE void controlChange(int channel, int controller, int value);
    void pitchBend(int channel, int value);
    Q_INVOKABLE void setChannelVolume(int channel, double value);
    Q_INVOKABLE void setChannelPan(int channel, double value);
    Q_INVOKABLE void setMasterVolume(double value);
    Q_INVOKABLE void setChannelMute(int channel, bool muted);
    Q_INVOKABLE void setChannelSolo(int channel, bool solo);
    Q_INVOKABLE void setEffects(bool reverb, bool chorus);
    Q_INVOKABLE void saveScene(const QString &name);
    Q_INVOKABLE bool loadScene(const QString &name);
    Q_INVOKABLE void deleteScene(const QString &name);

signals:
    void statusChanged();
    void engineRunningChanged();
    void midiInputRunningChanged();
    void midiEventReceived(int type, int channel, int data1, int data2);
    void soundFontsChanged();
    void presetsChanged();
    void scenesChanged();
    void effectsChanged();
    void masterVolumeChanged();
    void channelsChanged();

private:
    static int handleMidiEvent(void *data, fluid_midi_event_t *event);
    int allocateSynthChannel() const;
    struct InstrumentLayer {
        int synthChannel = -1;
        int soundFontId = -1;
        int bank = 0;
        int program = 0;
        QString soundFontName;
        QString presetName;
    };

    void setStatus(const QString &message);
    void refreshPresets();
    QString scenesDirectory() const;
    QJsonObject captureScene() const;
    void applyScene(const QJsonObject &scene);

    fluid_settings_t *m_settings = nullptr;
    fluid_synth_t *m_synth = nullptr;
    fluid_audio_driver_t *m_audio = nullptr;
    fluid_midi_driver_t *m_midi = nullptr;
    bool m_midiInputRunning = false;
    int m_soundFontId = -1;
    QString m_status = QStringLiteral("Motor parado");
    QStringList m_soundFonts;
    QStringList m_soundFontPaths;
    QList<int> m_soundFontIds;
    QStringList m_presets;
    QString m_activeSoundFont;
    bool m_reverb = true;
    bool m_chorus = true;
    double m_masterVolume = 0.7;
    double m_volumes[16];
    double m_pans[16];
    bool m_mutes[16];
    bool m_solos[16];
    int m_programs[16];
    int m_channelSoundFontIds[16];
    int m_channelBanks[16];
    int m_channelPresetNumbers[16];
    QString m_channelSoundFontNames[16];
    QString m_channelPresetNames[16];
    QVector<InstrumentLayer> m_channelLayers[16];
};
