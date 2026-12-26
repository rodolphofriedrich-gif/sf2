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
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "MIXER MIDI"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
                            Label { text: "16 canais"; color: appWindow.textMuted; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Canais 1–8"
                                checkable: true
                                checked: appWindow.currentBank === 0
                                onClicked: appWindow.currentBank = 0
                                palette.buttonText: checked ? "#ffffff" : appWindow.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#51442D" : appWindow.panel; border.color: appWindow.line }
                            }
                            Button {
                                text: "Canais 9–16"
                                checkable: true
                                checked: appWindow.currentBank === 1
                                onClicked: appWindow.currentBank = 1
                                palette.buttonText: checked ? "#ffffff" : appWindow.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#51442D" : appWindow.panel; border.color: appWindow.line }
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
                                    channelNumber: index + appWindow.currentBank * 8 + 1
                                    channelData: studio.channels[channelNumber - 1]
                                    studio: studio
                                    theme: appWindow.theme
                                    onAssignInstrument: (channel, soundFont) => {
                                        appWindow.currentPresetChannel = channel
                                        appWindow.currentPresetSoundFont = soundFont
                                        appWindow.openPresetDialog()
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
                            Label { text: "REVERB     CHORUS     DELAY"; color: appWindow.textMuted; font.pixelSize: 10 }
                            Item { Layout.fillWidth: true }
                            Label { text: "Mute múltiplo • Solo exclusivo • Camadas por canal"; color: appWindow.textMuted; font.pixelSize: 9 }
                        }
                    }
                }
