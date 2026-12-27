import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolBar {
    id: control
    required property var studio
    required property var theme
    implicitHeight: 72

    background: Rectangle { color: control.theme.background }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        spacing: 10

        ColumnLayout {
            spacing: 0
            Label {
                text: "FLUIDSYNTH STUDIO"
                color: control.theme.textMain
                font.pixelSize: 16
                font.bold: true
            }
            Label {
                text: "LINUX  ·  WORKSTATION MIDI"
                color: control.theme.textMuted
                font.pixelSize: 9
                font.letterSpacing: 1
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 34
            color: control.theme.line
        }

        ColumnLayout {
            Layout.preferredWidth: 220
            spacing: 2
            Label {
                text: control.studio.engineRunning ? "● MOTOR ATIVO" : "● MOTOR PARADO"
                color: control.studio.engineRunning ? control.theme.success : control.theme.danger
                font.pixelSize: 11
                font.bold: true
            }
            Label {
                text: control.studio.status
                color: control.theme.textMuted
                font.pixelSize: 10
                elide: Text.ElideRight
                Layout.fillWidth: true
                HoverHandler { id: statusHover }
                ToolTip.visible: statusHover.hovered
                ToolTip.text: control.studio.status
            }
        }

        Item { Layout.fillWidth: true }

        Frame {
            Layout.preferredWidth: 205
            Layout.preferredHeight: 48
            padding: 5
            background: Rectangle {
                color: control.theme.surface
                radius: 7
                border.color: control.theme.accentBorder
            }
            RowLayout {
                anchors.fill: parent
                spacing: 6
                Label {
                    text: "MASTER"
                    color: control.theme.textMuted
                    font.pixelSize: 9
                    font.bold: true
                }
                Slider {
                    id: masterLevel
                    Layout.fillWidth: true
                    from: 0
                    to: 1
                    stepSize: 0.01
                    value: control.studio.masterVolume
                    onMoved: control.studio.setMasterVolume(value)
                    ToolTip.visible: pressed
                    ToolTip.text: Math.round(value * 127)
                }
                Label {
                    text: Math.round(control.studio.masterVolume * 127)
                    color: control.theme.textMain
                    font.pixelSize: 11
                    font.family: control.theme.technicalFont
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 27
                }
            }
        }

        Button {
            text: "PANIC GLOBAL"
            Layout.preferredWidth: 100
            Layout.preferredHeight: 36
            font.pixelSize: 9
            font.bold: true
            onClicked: control.studio.panic()
            palette.buttonText: control.theme.dangerText
            background: Rectangle {
                color: control.theme.dangerBg
                radius: 6
                border.color: parent.visualFocus ? control.theme.textStrong : control.theme.dangerBorder
                border.width: parent.visualFocus ? 2 : 1
            }
        }

        Button {
            text: control.studio.engineRunning ? "PARAR MOTOR" : "INICIAR MOTOR"
            font.pixelSize: 10
            font.bold: true
            Layout.preferredWidth: 112
            Layout.preferredHeight: 36
            onClicked: control.studio.engineRunning
                       ? control.studio.stopEngine()
                       : control.studio.startEngine()
            palette.buttonText: control.theme.textStrong
            background: Rectangle {
                color: control.studio.engineRunning
                       ? control.theme.surfaceRaised : control.theme.buttonBg
                radius: 7
                border.color: parent.visualFocus ? control.theme.textStrong :
                              (control.studio.engineRunning ? control.theme.line : control.theme.buttonBorder)
                border.width: parent.visualFocus ? 2 : 1
            }
        }
    }
}
