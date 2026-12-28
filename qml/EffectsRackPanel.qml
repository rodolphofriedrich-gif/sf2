import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property var theme
    required property var appWindow
    property int selectedTrackIndex: -1
    property int selectedLayerIndex: -1
    property var selectedTrack: null
    property var selectedLayer: ({})
    property bool hasLayer: false
    property string activeModule: ""
    readonly property string moduleId: "Efeitos & Envios · FX Rack"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    InspectorSection {
                id: section
                        width: root.width
                        theme: root.theme
                        visible: root.activeModule === "Efeitos & Envios · FX Rack"
                        title: "EFEITOS & ENVIOS · FX RACK"
                        moduleId: "Efeitos & Envios · FX Rack"
                        activeModule: root.activeModule
                        summary: (studio.reverbEnabled ? "Reverb ON" : "Reverb BYPASS") +
                                 " · " + (studio.chorusEnabled ? "Chorus ON" : "Chorus BYPASS")
    
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 9
    
                            Frame {
                                Layout.fillWidth: true
                                padding: 8
                                background: Rectangle {
                                    color: root.theme.surfaceDeep
                                    radius: 6
                                    border.color: root.theme.line
                                }
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label {
                                            text: "REVERB · FLUIDSYNTH"
                                            color: root.theme.sectionHeader
                                            font.pixelSize: 11
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }
                                        Switch {
                                            palette.highlight: root.theme.accent
                                            id: reverbToggle
                                            Binding { target: reverbToggle; property: "checked"; value: root.studio.reverbEnabled }
                                            onToggled: root.studio.setEffects(checked, root.studio.chorusEnabled)
                                        }
                                    }
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        rowSpacing: 5
                                        columnSpacing: 12
    
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Room size"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: reverbRoom
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 1
                                                stepSize: 0.01
                                                value: studio.reverbRoomSize
                                                onMoved: studio.setReverbParameters(value, studio.reverbDamping,
                                                    studio.reverbWidth, studio.reverbLevel)
                                            }
                                            Label { text: studio.reverbRoomSize.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Damping"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: reverbDamping
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 1
                                                stepSize: 0.01
                                                value: studio.reverbDamping
                                                onMoved: studio.setReverbParameters(studio.reverbRoomSize, value,
                                                    studio.reverbWidth, studio.reverbLevel)
                                            }
                                            Label { text: studio.reverbDamping.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Stereo width"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: reverbWidth
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 100
                                                stepSize: 1
                                                value: studio.reverbWidth
                                                onMoved: studio.setReverbParameters(studio.reverbRoomSize,
                                                    studio.reverbDamping, value, studio.reverbLevel)
                                            }
                                            Label { text: Math.round(studio.reverbWidth) + "%"; color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Effect level"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: reverbLevel
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 1
                                                stepSize: 0.01
                                                value: studio.reverbLevel
                                                onMoved: studio.setReverbParameters(studio.reverbRoomSize,
                                                    studio.reverbDamping, studio.reverbWidth, value)
                                            }
                                            Label { text: studio.reverbLevel.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                    }
                                }
                            }
    
                            Frame {
                                Layout.fillWidth: true
                                padding: 8
                                background: Rectangle {
                                    color: root.theme.surfaceDeep
                                    radius: 6
                                    border.color: root.theme.line
                                }
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 6
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label {
                                            text: "CHORUS · FLUIDSYNTH"
                                            color: root.theme.sectionHeader
                                            font.pixelSize: 11
                                            font.bold: true
                                            Layout.fillWidth: true
                                        }
                                        Switch {
                                            palette.highlight: root.theme.accent
                                            id: chorusToggle
                                            Binding { target: chorusToggle; property: "checked"; value: root.studio.chorusEnabled }
                                            onToggled: root.studio.setEffects(root.studio.reverbEnabled, checked)
                                        }
                                    }
                                    GridLayout {
                                        Layout.fillWidth: true
                                        columns: 2
                                        rowSpacing: 5
                                        columnSpacing: 12
    
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Voices"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: chorusVoices
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 12
                                                stepSize: 1
                                                value: studio.chorusVoices
                                                onMoved: studio.setChorusParameters(Math.round(value), studio.chorusLevel,
                                                    studio.chorusSpeed, studio.chorusDepth, studio.chorusType)
                                            }
                                            Label { text: String(studio.chorusVoices); color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Level"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: chorusLevel
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 10
                                                stepSize: 0.1
                                                value: studio.chorusLevel
                                                onMoved: studio.setChorusParameters(studio.chorusVoices, value,
                                                    studio.chorusSpeed, studio.chorusDepth, studio.chorusType)
                                            }
                                            Label { text: studio.chorusLevel.toFixed(1); color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Rate"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: chorusSpeed
                                                Layout.fillWidth: true
                                                from: 0.1
                                                to: 5
                                                stepSize: 0.05
                                                value: studio.chorusSpeed
                                                onMoved: studio.setChorusParameters(studio.chorusVoices, studio.chorusLevel,
                                                    value, studio.chorusDepth, studio.chorusType)
                                            }
                                            Label { text: studio.chorusSpeed.toFixed(2) + " Hz"; color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            Label { text: "Depth"; color: root.theme.textMuted; font.pixelSize: 11 }
                                            Slider {
                                                id: chorusDepth
                                                Layout.fillWidth: true
                                                from: 0
                                                to: 21
                                                stepSize: 0.1
                                                value: studio.chorusDepth
                                                onMoved: studio.setChorusParameters(studio.chorusVoices, studio.chorusLevel,
                                                    studio.chorusSpeed, value, studio.chorusType)
                                            }
                                            Label { text: studio.chorusDepth.toFixed(1) + " ms"; color: root.theme.textMain; font.pixelSize: 11 }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Waveform"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        ComboBox {
                                            id: chorusWaveform
                                            Layout.preferredWidth: 150
                                            Layout.preferredHeight: 28
                                            model: ["Senoidal", "Triangular"]
                                            currentIndex: studio.chorusType
                                            onActivated: studio.setChorusParameters(studio.chorusVoices,
                                                studio.chorusLevel, studio.chorusSpeed, studio.chorusDepth, currentIndex)
                                        }
                                    }
                                }
                            }
    
                            Label {
                                text: "Delay, EQ, Drive e Compressor não são módulos nativos deste caminho de efeitos do FluidSynth; não foram apresentados como controles funcionais."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }
                    }
}
