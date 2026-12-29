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
        visible: root.activeModule === root.moduleId
        title: "EFEITOS & ENVIOS · FX RACK"
        moduleId: root.moduleId
        activeModule: root.activeModule
        summary: (studio.reverbEnabled ? "Reverb ON" : "Reverb BYPASS") +
                 " · " + (studio.chorusEnabled ? "Chorus ON" : "Chorus BYPASS")

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Button {
                    text: "↺ Resetar efeitos"
                    Layout.preferredHeight: 28
                    font.pixelSize: 10
                    onClicked: root.studio.resetEffects()
                    ToolTip.visible: hovered
                    ToolTip.text: "Restaurar Reverb e Chorus aos valores padrão"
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
                                Binding {
                                    target: reverbRoom
                                    property: "value"
                                    value: studio.reverbRoomSize
                                    when: !reverbRoom.pressed
                                }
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
                                Binding {
                                    target: reverbDamping
                                    property: "value"
                                    value: studio.reverbDamping
                                    when: !reverbDamping.pressed
                                }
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
                                Binding {
                                    target: reverbWidth
                                    property: "value"
                                    value: studio.reverbWidth
                                    when: !reverbWidth.pressed
                                }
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
                                Binding {
                                    target: reverbLevel
                                    property: "value"
                                    value: studio.reverbLevel
                                    when: !reverbLevel.pressed
                                }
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
                                Binding {
                                    target: chorusVoices
                                    property: "value"
                                    value: studio.chorusVoices
                                    when: !chorusVoices.pressed
                                }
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
                                Binding {
                                    target: chorusLevel
                                    property: "value"
                                    value: studio.chorusLevel
                                    when: !chorusLevel.pressed
                                }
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
                                Binding {
                                    target: chorusSpeed
                                    property: "value"
                                    value: studio.chorusSpeed
                                    when: !chorusSpeed.pressed
                                }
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
                                Binding {
                                    target: chorusDepth
                                    property: "value"
                                    value: studio.chorusDepth
                                    when: !chorusDepth.pressed
                                }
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
                            Binding {
                                target: chorusWaveform
                                property: "currentIndex"
                                value: studio.chorusType
                                when: !chorusWaveform.popup.visible
                            }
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
