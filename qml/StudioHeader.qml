import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ToolBar {
    id: control
    required property var studio
    required property var theme
    required property int selectedTrackIndex
    required property int trackCount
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
            Layout.alignment: Qt.AlignVCenter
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
                font.pixelSize: 11
                font.letterSpacing: 1
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 1
            Layout.preferredHeight: 38
            color: control.theme.line
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 205
            spacing: 2
            Label {
                text: control.studio.engineRunning ? "● MOTOR ATIVO" : "● MOTOR PARADO"
                color: control.studio.engineRunning ? control.theme.success : control.theme.danger
                font.pixelSize: 12
                font.bold: true
            }
            Label {
                text: control.studio.engineRunning
                      ? control.studio.status
                      : (control.studio.activeSoundFont.length > 0
                         ? "SoundFont ativo: " + control.studio.activeSoundFont
                         : "Nenhum instrumento ativo")
                color: control.theme.textMuted
                font.pixelSize: 11
                elide: Text.ElideRight
                Layout.fillWidth: true
                HoverHandler { id: statusHover }
                ToolTip.visible: statusHover.hovered
                ToolTip.text: control.studio.status
            }
        }

        Button {
            id: inspectorButton
            Layout.alignment: Qt.AlignVCenter
            text: "INSPECTOR · " + control.activeInspectorModule + "  ▾"
            Layout.preferredHeight: 36
            Layout.preferredWidth: 260
            font.pixelSize: 11
            onClicked: inspectorMenu.popup(inspectorButton, 0, inspectorButton.height + 6)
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
            width: 306
            padding: 5
            background: Rectangle {
                color: "#1E1E29"
                radius: 8
                border.color: "#3D3D56"
            }
            MenuItem {
                text: "Instrumento & Timbre"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Envelope · Amp ADSR"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Filtro · Low-Pass / Modulação"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "LFO · Vibrato"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Efeitos & Envios · FX Rack"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Master DSP · Processamento"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Cenas / Snapshots"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "SoundFonts & Presets"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Áudio, MIDI & Roteamento"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
            MenuItem {
                text: "Configurações do Estúdio"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                checkable: true
                autoExclusive: true
                checked: control.activeInspectorModule === text
                onTriggered: control.inspectorModuleSelected(text)
            }
        }

        Button {
            id: actionsButton
            Layout.alignment: Qt.AlignVCenter
            text: "AÇÕES  ▾"
            Layout.preferredHeight: 36
            Layout.preferredWidth: 92
            font.pixelSize: 11
            onClicked: trackActionsMenu.popup(actionsButton, 0, actionsButton.height + 6)
            palette.buttonText: control.theme.textMain
            background: Rectangle {
                color: control.theme.surfaceRaised
                radius: 6
                border.color: control.theme.line
            }
        }

        Menu {
            id: trackActionsMenu
            width: 218
            padding: 5
            background: Rectangle {
                color: "#1E1E29"
                radius: 8
                border.color: "#3D3D56"
            }
            MenuItem {
                text: "Reset mix"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                onTriggered: control.resetMixRequested()
            }
            MenuSeparator {}
            MenuItem {
                text: "Duplicar faixa"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                enabled: control.selectedTrackIndex >= 0 && control.trackCount < 16
                onTriggered: control.duplicateTrackRequested()
            }
            MenuItem {
                text: "Excluir faixa"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                enabled: control.selectedTrackIndex >= 0 && control.trackCount > 1
                onTriggered: control.removeTrackRequested()
            }
            MenuSeparator {}
            MenuItem {
                text: "+ Nova faixa"
                height: 35
                font.pixelSize: 13
                palette.text: "#F1F0F7"
                palette.buttonText: "#F1F0F7"
                background: Rectangle {
                    color: parent.highlighted ? "rgba(157,107,255,0.16)" : "transparent"
                    radius: 5
                    border.color: parent.checked ? "#9D6BFF" : "transparent"
                    border.width: parent.checked ? 1 : 0
                }
                enabled: control.trackCount < 16
                onTriggered: control.addTrackRequested()
            }
        }

        Item { Layout.fillWidth: true }

        Frame {
            Layout.alignment: Qt.AlignVCenter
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
                    Layout.preferredWidth: 60
                    Layout.preferredHeight: 60
                    theme: control.theme
                    caption: "MASTER"
                    from: 0
                    to: 127
                    resetValue: 89
                    sourceValue: control.studio.masterVolume * 127
                    onValueEdited: editedValue => control.studio.setMasterVolume(editedValue / 127.0)
                    onResetRequested: control.studio.setMasterVolume(0.7)
                }
                ColumnLayout {
                    Layout.alignment: Qt.AlignVCenter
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
                        font.pixelSize: 11
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }
                ToolButton {
                    text: "↺"
                    Layout.preferredWidth: 25
                    Layout.preferredHeight: 26
                    padding: 0
                    font.pixelSize: 15
                    onClicked: control.studio.setMasterVolume(0.7)
                    ToolTip.visible: hovered
                    ToolTip.text: "Resetar volume MASTER para 0,7"
                }
            }
        }

        Button {
            Layout.alignment: Qt.AlignVCenter
            text: "⚠ PANIC"
            Layout.preferredWidth: 94
            Layout.preferredHeight: 38
            font.pixelSize: 11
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
            Layout.alignment: Qt.AlignVCenter
            text: control.studio.engineRunning ? "PARAR MOTOR" : "INICIAR MOTOR"
            font.pixelSize: 11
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
