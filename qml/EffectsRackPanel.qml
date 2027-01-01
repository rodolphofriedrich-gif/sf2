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
                            text: "REVERB · FLUIDSYNTH · GLOBAL"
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

                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Room size"
                            from: 0
                            to: 1
                            stepSize: 0.01
                            decimals: 2
                            value: root.studio.reverbRoomSize
                            onValueEdited: newValue => root.studio.setReverbParameters(newValue, root.studio.reverbDamping, root.studio.reverbWidth, root.studio.reverbLevel)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Damping"
                            from: 0
                            to: 1
                            stepSize: 0.01
                            decimals: 2
                            value: root.studio.reverbDamping
                            onValueEdited: newValue => root.studio.setReverbParameters(root.studio.reverbRoomSize, newValue, root.studio.reverbWidth, root.studio.reverbLevel)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Stereo width"
                            from: 0
                            to: 100
                            stepSize: 1
                            decimals: 0
                            suffix: "%"
                            value: root.studio.reverbWidth
                            onValueEdited: newValue => root.studio.setReverbParameters(root.studio.reverbRoomSize, root.studio.reverbDamping, newValue, root.studio.reverbLevel)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Effect level"
                            from: 0
                            to: 1
                            stepSize: 0.01
                            decimals: 2
                            value: root.studio.reverbLevel
                            onValueEdited: newValue => root.studio.setReverbParameters(root.studio.reverbRoomSize, root.studio.reverbDamping, root.studio.reverbWidth, newValue)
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
                            text: "CHORUS · FLUIDSYNTH · GLOBAL"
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

                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Voices"
                            from: 0
                            to: 12
                            stepSize: 1
                            decimals: 0
                            value: root.studio.chorusVoices
                            onValueEdited: newValue => root.studio.setChorusParameters(Math.round(newValue), root.studio.chorusLevel, root.studio.chorusSpeed, root.studio.chorusDepth, root.studio.chorusType)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Level"
                            from: 0
                            to: 10
                            stepSize: 0.1
                            decimals: 1
                            value: root.studio.chorusLevel
                            onValueEdited: newValue => root.studio.setChorusParameters(root.studio.chorusVoices, newValue, root.studio.chorusSpeed, root.studio.chorusDepth, root.studio.chorusType)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Rate"
                            from: 0.1
                            to: 5
                            stepSize: 0.05
                            decimals: 2
                            suffix: " Hz"
                            value: root.studio.chorusSpeed
                            onValueEdited: newValue => root.studio.setChorusParameters(root.studio.chorusVoices, root.studio.chorusLevel, newValue, root.studio.chorusDepth, root.studio.chorusType)
                        }
                        EditableValueSlider {
                            Layout.fillWidth: true
                            theme: root.theme
                            caption: "Depth"
                            from: 0
                            to: 21
                            stepSize: 0.1
                            decimals: 1
                            suffix: " ms"
                            value: root.studio.chorusDepth
                            onValueEdited: newValue => root.studio.setChorusParameters(root.studio.chorusVoices, root.studio.chorusLevel, root.studio.chorusSpeed, newValue, root.studio.chorusType)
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
                text: "ESCOPO GLOBAL · Reverb e Chorus nativos do FluidSynth afetam o motor inteiro. Os envios REV/CHO por faixa ficam no Mixer; os offsets de camada ficam em Som/Camada."
                color: root.theme.accentLight
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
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
