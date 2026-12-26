import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme
    property bool showKeyboard: false
    property int keyboardChannel: 0

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            Label { text: "MIXER MIDI"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
            Label { text: "16 canais"; color: appWindow.textMuted; font.pixelSize: 11 }
            Item { Layout.fillWidth: true }

            // Botões-tab: NÃO usar checkable (o binding de `checked:` quebra no clique).
            Button {
                text: "Canais 1–8"
                onClicked: appWindow.currentBank = 0
                palette.buttonText: appWindow.currentBank === 0 ? appWindow.theme.textStrong : appWindow.textMuted
                background: Rectangle {
                    radius: 7
                    color: appWindow.currentBank === 0 ? appWindow.theme.buttonBg : appWindow.panel
                    border.color: appWindow.currentBank === 0 ? appWindow.theme.buttonBorder : appWindow.line
                }
            }
            Button {
                text: "Canais 9–16"
                onClicked: appWindow.currentBank = 1
                palette.buttonText: appWindow.currentBank === 1 ? appWindow.theme.textStrong : appWindow.textMuted
                background: Rectangle {
                    radius: 7
                    color: appWindow.currentBank === 1 ? appWindow.theme.buttonBg : appWindow.panel
                    border.color: appWindow.currentBank === 1 ? appWindow.theme.buttonBorder : appWindow.line
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Repeater {
                model: 8
                delegate: MidiChannelStrip {
                    required property int index
                    channelNumber: index + appWindow.currentBank * 8 + 1
                    channelData: root.studio.channels[channelNumber - 1]
                    studio: root.studio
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
                background: Rectangle { color: appWindow.theme.masterBg; radius: 9; border.color: appWindow.accent }

                ColumnLayout {
                    anchors.fill: parent
                    Label { text: "MASTER"; color: appWindow.theme.masterText; font.pixelSize: 10; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                    Item { Layout.fillHeight: true }

                    StudioFader {
                        id: masterFader
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignHCenter
                        compact: true
                        theme: appWindow.theme
                        value: studio.masterVolume * 127
                        onMoved: studio.setMasterVolume(value / 127.0)
                    }

                    Label { text: Math.round(masterFader.value); color: appWindow.theme.masterText; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                    Label { text: "SAÍDA"; color: appWindow.theme.masterText; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Button {
                text: root.showKeyboard ? "Ocultar teclado" : "Teclado virtual"
                onClicked: root.showKeyboard = !root.showKeyboard
                palette.buttonText: appWindow.textMain
                background: Rectangle { color: appWindow.panelRaised; radius: 6; border.color: appWindow.line }
            }
            Label { text: "CANAL DO TECLADO"; color: appWindow.textMuted; font.pixelSize: 9 }
            ComboBox {
                Layout.preferredWidth: 108
                model: ["Canal 1","Canal 2","Canal 3","Canal 4","Canal 5","Canal 6","Canal 7","Canal 8",
                        "Canal 9","Canal 10","Canal 11","Canal 12","Canal 13","Canal 14","Canal 15","Canal 16"]
                currentIndex: root.keyboardChannel
                onActivated: root.keyboardChannel = currentIndex
            }
            Item { Layout.fillWidth: true }
            Label { text: "Mute múltiplo • Solo exclusivo • Camadas por canal"; color: appWindow.textMuted; font.pixelSize: 9 }
        }

        OnScreenKeyboard {
            Layout.fillWidth: true
            Layout.preferredHeight: root.showKeyboard ? 92 : 0
            Layout.minimumHeight: 0
            visible: root.showKeyboard
            studio: root.studio
            midiChannel: root.keyboardChannel
        }
    }
}
