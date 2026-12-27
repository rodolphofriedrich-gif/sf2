import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Label { text: "ÁUDIO E MIDI"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
            Item { Layout.fillWidth: true }
            Button {
                text: "↻ Atualizar dispositivos"
                enabled: studio.engineRunning
                onClicked: studio.refreshMidiDevices()
                palette.buttonText: appWindow.textMain
                background: Rectangle { color: appWindow.panelRaised; radius: 7; border.color: appWindow.line }
            }
        }

        Label {
            text: "Cada faixa escolhe o canal MIDI que recebe. O controlador pode preservar o canal enviado ou forçar um canal de roteamento."
            color: appWindow.textMuted
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

            ColumnLayout {
                anchors.fill: parent
                spacing: 9

                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "CONTROLADORES MIDI DISPONÍVEIS"; color: appWindow.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                    Item { Layout.fillWidth: true }
                    Label {
                        text: studio.midiInputRunning ? "ALSA SEQUENCER ATIVO" : "MOTOR DESLIGADO"
                        color: studio.midiInputRunning ? appWindow.success : appWindow.accent
                        font.pixelSize: 11
                    }
                }

                Label {
                    Layout.fillWidth: true
                    visible: !studio.engineRunning
                    text: "Ligue o motor para listar, conectar e configurar os controladores MIDI."
                    color: appWindow.textMuted
                    wrapMode: Text.WordWrap
                }
                Label {
                    Layout.fillWidth: true
                    visible: studio.engineRunning && studio.midiDevices.length === 0
                    text: "Nenhuma porta MIDI de entrada foi encontrada. Conecte o controlador e atualize a lista."
                    color: appWindow.textMuted
                    wrapMode: Text.WordWrap
                }

                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 150
                    Layout.preferredHeight: 310
                    clip: true
                    spacing: 7
                    model: studio.midiDevices
                    activeFocusOnTab: true
                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                        width: 10
                        contentItem: Rectangle {
                            radius: 5
                            color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                        }
                    }

                    delegate: Frame {
                        required property var modelData
                        width: ListView.view.width
                        height: 82
                        padding: 9
                        background: Rectangle {
                            color: appWindow.panelRaised
                            radius: 7
                            border.color: modelData.connected ? appWindow.theme.successBorder : appWindow.line
                        }

                        RowLayout {
                            anchors.fill: parent
                            spacing: 10

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Label {
                                    text: modelData.name
                                    color: appWindow.textMain
                                    font.pixelSize: 13
                                    font.bold: true
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: modelData.connected ? "Conectado" : "Desconectado"
                                    color: modelData.connected ? appWindow.success : appWindow.textMuted
                                    font.pixelSize: 11
                                }
                            }

                            Label { text: "ROTEAMENTO"; color: appWindow.textMuted; font.pixelSize: 10 }

                            ComboBox {
                                Layout.preferredWidth: 205
                                Layout.minimumWidth: 190
                                Layout.preferredHeight: 36
                                font.pixelSize: 11
                                model: ["Seguir canal MIDI", "Forçar MIDI 1","Forçar MIDI 2","Forçar MIDI 3","Forçar MIDI 4",
                                        "Forçar MIDI 5","Forçar MIDI 6","Forçar MIDI 7","Forçar MIDI 8",
                                        "Forçar MIDI 9","Forçar MIDI 10","Forçar MIDI 11","Forçar MIDI 12",
                                        "Forçar MIDI 13","Forçar MIDI 14","Forçar MIDI 15","Forçar MIDI 16"]
                                currentIndex: modelData.channel + 1
                                onActivated: studio.setMidiDeviceChannel(modelData.id, currentIndex - 1)
                                palette.buttonText: appWindow.textMain
                                background: Rectangle {
                                    color: appWindow.theme.surfaceDeep
                                    radius: 5
                                    border.color: parent.visualFocus ? appWindow.accent : appWindow.line
                                    border.width: parent.visualFocus ? 2 : 1
                                }
                            }

                            Button {
                                text: modelData.connected ? "Desconectar" : "Conectar"
                                Layout.preferredWidth: 112
                                Layout.preferredHeight: 36
                                font.pixelSize: 11
                                onClicked: modelData.connected
                                         ? studio.disconnectMidiDevice(modelData.id)
                                         : studio.connectMidiDevice(modelData.id)
                                palette.buttonText: appWindow.theme.textStrong
                                background: Rectangle {
                                    color: modelData.connected ? appWindow.theme.masterBg : appWindow.theme.buttonBg
                                    radius: 6
                                    border.color: modelData.connected ? appWindow.theme.dangerBorder : appWindow.theme.buttonBorder
                                }
                            }
                        }
                    }
                }

                Frame {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 150
                    padding: 7
                    background: Rectangle { color: appWindow.theme.surfaceDeep; radius: 7; border.color: appWindow.line }
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 4
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "ATIVIDADE MIDI RECENTE"; color: appWindow.theme.sectionHeader; font.pixelSize: 12; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Label { text: "ÚLTIMOS 10 EVENTOS"; color: appWindow.textMuted; font.pixelSize: 10 }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: studio.recentMidiEvents
                            activeFocusOnTab: true
                            ScrollBar.vertical: ScrollBar {
                                policy: ScrollBar.AsNeeded
                                width: 8
                                contentItem: Rectangle {
                                    radius: 4
                                    color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                                }
                            }
                            delegate: RowLayout {
                                required property var modelData
                                width: ListView.view.width
                                spacing: 8
                                Label { text: modelData.time; color: appWindow.textMuted; font.pixelSize: 11; font.family: appWindow.theme.technicalFont }
                                Label { text: "CH " + modelData.channel; color: appWindow.accent; font.pixelSize: 11 }
                                Label { text: modelData.text; color: appWindow.textMain; font.pixelSize: 12; Layout.fillWidth: true }
                            }
                        }
                        Label {
                            visible: studio.recentMidiEvents.length === 0
                            text: "Aguardando notas e controles MIDI..."
                            color: appWindow.textMuted
                            font.pixelSize: 9
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    text: "Cada faixa pode ouvir MIDI 1–16 ou Todos. Dispositivos podem preservar o canal transmitido ou forçar um único canal. Mais de uma faixa pode ouvir o mesmo canal, com mixagem independente."
                    color: appWindow.textMuted
                    font.pixelSize: 12
                    wrapMode: Text.WordWrap
                }
            }
        }
    }
}
