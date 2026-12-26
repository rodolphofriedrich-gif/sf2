import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

{
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "MIXER MIDI"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Label { text: "16 canais"; color: window.textMuted; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Canais 1–8"
                                checkable: true
                                checked: window.currentBank === 0
                                onClicked: window.currentBank = 0
                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#51442D" : window.panel; border.color: window.line }
                            }
                            Button {
                                text: "Canais 9–16"
                                checkable: true
                                checked: window.currentBank === 1
                                onClicked: window.currentBank = 1
                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#51442D" : window.panel; border.color: window.line }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#303438" }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            Repeater {
                                model: 8
                                delegate: MidiChannelStrip {
                                    required property int index
                                    channelNumber: index + window.currentBank * 8 + 1
                                    channelData: studio.channels[channelNumber - 1]
                                    studio: studio
                                    theme: window.theme
                                    onAssignInstrument: (channel, soundFont) => {
                                        window.currentPresetChannel = channel
                                        window.currentPresetSoundFont = soundFont
                                        presetDialog.open()
                                    }
                                }
                            }
                            Frame {
                                Layout.preferredWidth: 82
                                Layout.fillHeight: true
                                padding: 5
                                background: Rectangle { color: "#1B1D20"; radius: 9; border.color: "#D6A34A" }
                                ColumnLayout {
                                    anchors.fill: parent
                                    Label { text: "MASTER"; color: "#F2E4C5"; font.pixelSize: 10; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                                    Item { Layout.fillHeight: true }
                                    StudioFader {
                                        id: masterFader
                                        Layout.fillHeight: true
                                        Layout.alignment: Qt.AlignHCenter
                                        compact: true
                                        value: studio.masterVolume * 127
                                        onMoved: studio.setMasterVolume(value / 127.0)
                                    }
                                    Label { text: Math.round(masterFader.value); color: "#F2E4C5"; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                                    Label { text: "SAÍDA"; color: "#F2E4C5"; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "REVERB     CHORUS     DELAY"; color: window.textMuted; font.pixelSize: 10 }
                            Item { Layout.fillWidth: true }
                            Label { text: "Mute múltiplo • Solo exclusivo • Camadas por canal"; color: window.textMuted; font.pixelSize: 9 }
                        }
                    }
                }
