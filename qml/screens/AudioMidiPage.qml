import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

{
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        RowLayout {
                            Label { text: "ÁUDIO E MIDI"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "↻ Atualizar dispositivos"
                                enabled: studio.engineRunning
                                onClicked: studio.refreshMidiDevices()
                                palette.buttonText: window.textMain
                                background: Rectangle { color: window.panelRaised; radius: 7; border.color: window.line }
                            }
                        }
                        Label { text: "Conecte cada controlador e direcione sua execução para um canal lógico do mixer."; color: window.textMuted; font.pixelSize: 12; wrapMode: Text.WordWrap }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#303438" }
                        Frame {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 9
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "CONTROLADORES MIDI DISPONÍVEIS"; color: "#D8C69F"; font.pixelSize: 11; font.bold: true }
                                    Item { Layout.fillWidth: true }
                                    Label {
                                        text: studio.midiInputRunning ? "ALSA SEQUENCER ATIVO" : "MOTOR DESLIGADO"
                                        color: studio.midiInputRunning ? window.success : "#D6A34A"
                                        font.pixelSize: 9
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    visible: !studio.engineRunning
                                    text: "Ligue o motor para listar, conectar e configurar os controladores MIDI."
                                    color: window.textMuted
                                    wrapMode: Text.WordWrap
                                }
                                Label {
                                    Layout.fillWidth: true
                                    visible: studio.engineRunning && studio.midiDevices.length === 0
                                    text: "Nenhuma porta MIDI de entrada foi encontrada. Conecte o controlador e atualize a lista."
                                    color: window.textMuted
                                    wrapMode: Text.WordWrap
                                }
                                ListView {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    clip: true
                                    spacing: 7
                                    model: studio.midiDevices
                                    delegate: Frame {
                                        required property var modelData
                                        width: ListView.view.width
                                        height: 76
                                        padding: 8
                                        background: Rectangle {
                                            color: window.panelRaised
                                            radius: 7
                                            border.color: modelData.connected ? "#557A65" : window.line
                                        }
                                        RowLayout {
                                            anchors.fill: parent
                                            spacing: 10
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 3
                                                Label {
                                                    text: modelData.name
                                                    color: window.textMain
                                                    font.pixelSize: 11
                                                    font.bold: true
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                                Label {
                                                    text: modelData.connected ? "Conectado" : "Desconectado"
                                                    color: modelData.connected ? window.success : window.textMuted
                                                    font.pixelSize: 9
                                                }
                                            }
                                            Label { text: "CANAL"; color: window.textMuted; font.pixelSize: 9 }
                                            ComboBox {
                                                Layout.preferredWidth: 118
                                                model: ["Canal 1","Canal 2","Canal 3","Canal 4","Canal 5","Canal 6","Canal 7","Canal 8",
                                                        "Canal 9","Canal 10","Canal 11","Canal 12","Canal 13","Canal 14","Canal 15","Canal 16"]
                                                currentIndex: modelData.channel
                                                onActivated: studio.setMidiDeviceChannel(modelData.id, currentIndex)
                                            }
                                            Button {
                                                text: modelData.connected ? "Desconectar" : "Conectar"
                                                Layout.preferredWidth: 104
                                                onClicked: modelData.connected
                                                         ? studio.disconnectMidiDevice(modelData.id)
                                                         : studio.connectMidiDevice(modelData.id)
                                                palette.buttonText: "#ffffff"
                                                background: Rectangle {
                                                    color: modelData.connected ? "#40302F" : "#51442D"
                                                    radius: 6
                                                    border.color: modelData.connected ? "#87605A" : "#C6A15B"
                                                }
                                            }
                                        }
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: "Cada controlador conectado atua no canal selecionado. É possível conectar vários controladores e direcioná-los a canais diferentes. As camadas de instrumentos do canal continuam soando juntas."
                                    color: window.textMuted
                                    font.pixelSize: 10
                                    wrapMode: Text.WordWrap
                                }
                            }
                        }
                    }
                }
