import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolBar {
    id: control
    required property var studio
    required property var theme
    implicitHeight: 70

    background: Rectangle { color: control.theme.background }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 20
        anchors.rightMargin: 20
        spacing: 12

        Label {
            text: "FLUIDSYNTH"
            color: control.theme.textMain
            font.pixelSize: 17
            font.bold: true
        }
        Label {
            text: "STUDIO"
            color: control.theme.textSoft
            font.pixelSize: 15
            font.weight: Font.Light
            font.family: control.theme.interfaceFont
        }
        Label {
            text: "LINUX"
            color: control.theme.accent
            font.pixelSize: 9
            font.bold: true
            padding: 5
            background: Rectangle {
                color: control.theme.accentSoft
                radius: 5
                border.color: control.theme.line
            }
        }

        Item { Layout.fillWidth: true }

        Label {
            text: "MIXER DE FAIXAS  ·  16 CANAIS MIDI"
            color: control.theme.textMain
            font.pixelSize: 13
            font.family: control.theme.technicalFont
            padding: 11
            background: Rectangle {
                color: control.theme.surface
                radius: 8
                border.color: control.theme.line
            }
        }

        Item { Layout.fillWidth: true }

        Label {
            id: statusLabel
            text: (control.studio.engineRunning ? "● MOTOR ATIVO" : "● MOTOR PARADO") +
                  (control.studio.status.length > 0 ? "  ·  " + control.studio.status : "")
            color: control.studio.engineRunning ? control.theme.success : control.theme.danger
            font.pixelSize: 11
            font.bold: true
            elide: Text.ElideRight
            Layout.maximumWidth: 280
            HoverHandler { id: statusHover }
            ToolTip.visible: statusHover.hovered
            ToolTip.text: control.studio.status
        }

        Button {
            text: control.studio.engineRunning ? "PARAR MOTOR" : "INICIAR MOTOR"
            font.pixelSize: 10
            font.bold: true
            Layout.preferredWidth: 116
            Layout.preferredHeight: 38
            onClicked: control.studio.engineRunning
                       ? control.studio.stopEngine()
                       : control.studio.startEngine()
            palette.buttonText: control.theme.textStrong
            background: Rectangle {
                color: control.studio.engineRunning
                       ? control.theme.surfaceRaised : control.theme.buttonBg
                radius: 8
                border.color: parent.visualFocus ? control.theme.textStrong :
                              (control.studio.engineRunning ? control.theme.line : control.theme.buttonBorder)
                border.width: parent.visualFocus ? 2 : 1
            }
        }
    }
}
