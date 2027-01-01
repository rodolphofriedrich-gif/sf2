import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolBar {
    id: control
    required property var studio
    required property var theme
    required property int selectedTrackIndex
    required property int trackCount
    required property string activeWorkspace
    signal workspaceSelected(string workspaceId)

    implicitHeight: 88
    background: Rectangle { color: control.theme.background }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 8

        ColumnLayout {
            Layout.preferredWidth: 158
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Label { text: "FLUIDSYNTH STUDIO"; color: control.theme.textMain; font.pixelSize: 14; font.bold: true }
            Label { text: "LINUX · WORKSTATION MIDI"; color: control.theme.textMuted; font.pixelSize: 9; font.letterSpacing: 1 }
            Label {
                text: control.studio.engineRunning ? "● MOTOR ATIVO" : "● MOTOR PARADO"
                color: control.studio.engineRunning ? control.theme.success : control.theme.danger
                font.pixelSize: 10
                font.bold: true
            }
        }

        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: control.theme.line }

        Repeater {
            model: [
                { id: "Mixer", label: "MIXER" },
                { id: "Som / Camada", label: "SOM / CAMADA" },
                { id: "FX & Master", label: "FX & MASTER" },
                { id: "SoundFonts", label: "SOUNDFONTS" },
                { id: "Áudio & MIDI", label: "ÁUDIO & MIDI" },
                { id: "Projeto", label: "PROJETO" }
            ]
            delegate: Button {
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumWidth: 72
                Layout.preferredHeight: 42
                text: modelData.label
                font.pixelSize: 9
                font.bold: true
                palette.buttonText: control.activeWorkspace === modelData.id
                                    ? control.theme.textStrong : control.theme.textMuted
                background: Rectangle {
                    radius: 7
                    color: control.activeWorkspace === modelData.id ? control.theme.accent : control.theme.surfaceRaised
                    border.width: control.activeWorkspace === modelData.id ? 1 : 0
                    border.color: control.theme.accentLight
                }
                onClicked: control.workspaceSelected(modelData.id)
            }
        }

        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: control.theme.line }

        ColumnLayout {
            Layout.preferredWidth: 112
            Layout.minimumWidth: 104
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Label { text: "MASTER · PEAK/RMS dBFS"; color: control.theme.textMuted; font.pixelSize: 8; font.bold: true }
                Item { Layout.fillWidth: true }
                Label {
                    text: control.studio.audioFxPeakLeftDb >= 0 || control.studio.audioFxPeakRightDb >= 0 ? "CLIP" : "PEAK"
                    color: control.studio.audioFxPeakLeftDb >= 0 || control.studio.audioFxPeakRightDb >= 0
                           ? control.theme.danger : control.theme.textMuted
                    font.pixelSize: 8
                    font.bold: true
                }
            }
            Repeater {
                model: [
                    { label: "L", peak: control.studio.audioFxPeakLeftDb, rms: control.studio.audioFxRmsLeftDb },
                    { label: "R", peak: control.studio.audioFxPeakRightDb, rms: control.studio.audioFxRmsRightDb }
                ]
                delegate: RowLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 4
                    Label { text: modelData.label; color: control.theme.textMuted; font.pixelSize: 8; font.bold: true }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 6
                        radius: 2
                        color: control.theme.surfaceRaised
                        clip: true
                        Rectangle {
                            width: parent.width * Math.max(0, Math.min(1, (modelData.peak + 60) / 60))
                            height: parent.height
                            radius: 2
                            color: modelData.peak >= 0 ? control.theme.danger :
                                   (modelData.peak > -6 ? control.theme.warning : control.theme.success)
                        }
                    }
                    Label {
                        text: (modelData.peak <= -99 ? "−∞" : modelData.peak.toFixed(0)) + "/" + (modelData.rms <= -99 ? "−∞" : modelData.rms.toFixed(0))
                        color: control.theme.textMain
                        font.pixelSize: 8
                        font.family: control.theme.technicalFont
                        Layout.preferredWidth: 48
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }
        }

        Rectangle { Layout.preferredWidth: 1; Layout.preferredHeight: 48; color: control.theme.line }

        ColumnLayout {
            Layout.preferredWidth: 58
            spacing: 1
            Label { text: "FAIXAS"; color: control.theme.textMuted; font.pixelSize: 9 }
            Label {
                text: control.trackCount + " / 16"
                color: control.theme.textMain
                font.pixelSize: 16
                font.bold: true
                font.family: control.theme.technicalFont
            }
        }

        Button {
            text: "PANIC"
            Layout.preferredWidth: 66
            Layout.preferredHeight: 38
            font.pixelSize: 10
            font.bold: true
            onClicked: control.studio.panic()
            palette.buttonText: control.theme.dangerText
            background: Rectangle { color: control.theme.dangerBg; radius: 6; border.color: control.theme.dangerBorder }
        }

        Button {
            text: control.studio.engineRunning ? "PARAR" : "INICIAR"
            Layout.preferredWidth: 76
            Layout.preferredHeight: 38
            font.pixelSize: 10
            font.bold: true
            onClicked: control.studio.engineRunning ? control.studio.stopEngine() : control.studio.startEngine()
            palette.buttonText: control.theme.textStrong
            background: Rectangle {
                color: control.studio.engineRunning ? control.theme.surfaceRaised : control.theme.buttonBg
                radius: 6
                border.color: control.theme.buttonBorder
            }
        }
    }
}
