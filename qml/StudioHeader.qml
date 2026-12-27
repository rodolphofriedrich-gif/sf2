import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolBar {
    id: control
    required property var studio
    required property var theme
    required property int selectedTrackIndex
    required property string activeInspectorModule
    signal inspectorModuleSelected(string moduleId)
    signal resetMixRequested()
    signal duplicateTrackRequested()
    signal removeTrackRequested()
    signal addTrackRequested()
    implicitHeight: 76

    background: Rectangle { color: control.theme.background }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        spacing: 10

        ColumnLayout {
            spacing: 1
            Label {
                text: "FLUIDSYNTH STUDIO"
                color: control.theme.textMain
                font.pixelSize: 16
                font.bold: true
            }
            Label {
                text: "LINUX  ·  WORKSTATION MIDI"
                color: control.theme.textMuted
                font.pixelSize: 10
                font.letterSpacing: 1
            }
        }

        Rectangle {
            Layout.preferredWidth: 1
            Layout.preferredHeight: 38
            color: control.theme.line
        }

        ColumnLayout {
            Layout.preferredWidth: 205
            spacing: 2
            Label {
                text: control.studio.engineRunning ? "● MOTOR ATIVO" : "● MOTOR PARADO"
                color: control.studio.engineRunning ? control.theme.success : control.theme.danger
                font.pixelSize: 12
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

        Button {
            text: "INSPECTOR · " + control.activeInspectorModule + "  ▾"
            Layout.preferredHeight: 36
            Layout.preferredWidth: 218
            font.pixelSize: 10
            onClicked: inspectorMenu.open()
            palette.buttonText: control.theme.textMain
            background: Rectangle {
                color: control.theme.surfaceRaised
                radius: 6
                border.color: control.theme.accentBorder
            }
            ToolTip.visible: hovered
            ToolTip.text: "Módulo ativo: " + control.activeInspectorModule
        }

        Menu {
            id: inspectorMenu
            y: parent.height
            MenuItem { text: "Instrumento & Timbre"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Envelope · Amp ADSR"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Filtro · Low-Pass / Modulação"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "LFO · Vibrato"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Efeitos & Envios · FX Rack"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Master DSP · Processamento"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Cenas / Snapshots"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "SoundFonts & Presets"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Áudio, MIDI & Roteamento"; onTriggered: control.inspectorModuleSelected(text) }
            MenuItem { text: "Configurações do Estúdio"; onTriggered: control.inspectorModuleSelected(text) }
        }

        Button {
            text: "AÇÕES  ▾"
            Layout.preferredHeight: 36
            Layout.preferredWidth: 92
            font.pixelSize: 10
            onClicked: trackActionsMenu.open()
            palette.buttonText: control.theme.textMain
            background: Rectangle {
                color: control.theme.surfaceRaised
                radius: 6
                border.color: control.theme.line
            }
        }
        Menu {
            id: trackActionsMenu
            y: parent.height
            MenuItem { text: "Reset mix"; onTriggered: control.resetMixRequested() }
            MenuItem { text: "Duplicar faixa"; enabled: control.selectedTrackIndex >= 0; onTriggered: control.duplicateTrackRequested() }
            MenuItem { text: "Excluir faixa"; enabled: control.selectedTrackIndex >= 0; onTriggered: control.removeTrackRequested() }
            MenuItem { text: "+ Nova faixa"; onTriggered: control.addTrackRequested() }
        }

        Item { Layout.fillWidth: true }

        Frame {
            Layout.preferredWidth: 176
            Layout.preferredHeight: 66
            padding: 3
            background: Rectangle {
                color: control.theme.surface
                radius: 8
                border.color: control.theme.accentBorder
            }
            RowLayout {
                anchors.fill: parent
                spacing: 4
                StudioKnob {
                    id: masterKnob
                    Layout.preferredWidth: 58
                    Layout.preferredHeight: 60
                    theme: control.theme
                    caption: "MASTER"
                    from: 0
                    to: 127
                    value: control.studio.masterVolume * 127
                    onMoved: control.studio.setMasterVolume(value / 127.0)
                    onWheelEdited: editedValue => control.studio.setMasterVolume(editedValue / 127.0)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Label {
                        text: Math.round(masterKnob.value)
                        color: control.theme.textMain
                        font.pixelSize: 18
                        font.bold: true
                        font.family: control.theme.technicalFont
                    }
                    Label {
                        text: "NÍVEL DE SAÍDA"
                        color: control.theme.textMuted
                        font.pixelSize: 10
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
            }
        }

        Button {
            text: "⚠ PANIC"
            Layout.preferredWidth: 94
            Layout.preferredHeight: 38
            font.pixelSize: 10
            font.bold: true
            onClicked: control.studio.panic()
            palette.buttonText: control.theme.dangerText
            background: Rectangle {
                color: control.theme.dangerBg
                radius: 6
                border.color: parent.visualFocus ? control.theme.danger : control.theme.dangerBorder
                border.width: parent.visualFocus ? 2 : 1
            }
        }

        Button {
            text: control.studio.engineRunning ? "PARAR MOTOR" : "INICIAR MOTOR"
            font.pixelSize: 10
            font.bold: true
            Layout.preferredWidth: 112
            Layout.preferredHeight: 38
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
