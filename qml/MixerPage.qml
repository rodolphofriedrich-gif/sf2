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
    property int selectedTrackIndex: 0

    function selectTrack(index) {
        if (index >= 0 && index < studio.tracks.length)
            selectedTrackIndex = index
    }

    function addTrack() {
        const newIndex = studio.addTrack()
        if (newIndex >= 0) {
            selectedTrackIndex = newIndex
            appWindow.currentBank = newIndex >= 8 ? 1 : 0
        }
    }

    Connections {
        target: root.studio
        function onTracksChanged() {
            if (root.studio.tracks.length === 0) {
                root.selectedTrackIndex = -1
                appWindow.currentBank = 0
            } else {
                root.selectedTrackIndex = Math.min(root.selectedTrackIndex,
                                                   root.studio.tracks.length - 1)
                if (appWindow.currentBank === 1 && root.studio.tracks.length <= 8)
                    appWindow.currentBank = 0
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label { text: "MIXER · FAIXAS"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
            Label {
                text: studio.tracks.length + " / 16 faixas"
                color: appWindow.textMuted
                font.pixelSize: 10
            }
            Item { Layout.fillWidth: true }

            Button {
                text: "Reset mix"
                onClicked: studio.resetMixer()
                palette.buttonText: appWindow.textMain
                background: Rectangle { color: appWindow.panelRaised; radius: 6; border.color: appWindow.line }
            }
            Button {
                text: "Duplicar"
                enabled: root.selectedTrackIndex >= 0 && root.selectedTrackIndex < studio.tracks.length && studio.tracks.length < 16
                onClicked: {
                    studio.duplicateTrack(root.selectedTrackIndex)
                    if (studio.tracks.length > 8)
                        appWindow.currentBank = 1
                    root.selectedTrackIndex = studio.tracks.length - 1
                }
                palette.buttonText: appWindow.textMain
                background: Rectangle { color: appWindow.panelRaised; radius: 6; border.color: appWindow.line }
            }
            Button {
                text: "Excluir"
                enabled: root.selectedTrackIndex >= 0 && studio.tracks.length > 1
                onClicked: {
                    studio.removeTrack(root.selectedTrackIndex)
                    root.selectedTrackIndex = Math.max(0, Math.min(root.selectedTrackIndex,
                                                                    studio.tracks.length - 1))
                }
                palette.buttonText: appWindow.theme.dangerText
                background: Rectangle { color: appWindow.theme.dangerBg; radius: 6; border.color: appWindow.theme.dangerBorder }
            }
            Button {
                text: "+ Nova faixa"
                enabled: studio.tracks.length < 16
                onClicked: root.addTrack()
                palette.buttonText: appWindow.theme.textStrong
                background: Rectangle { color: appWindow.theme.buttonBg; radius: 6; border.color: appWindow.theme.buttonBorder }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: studio.tracks.length > 8
            Label { text: "PÁGINA"; color: appWindow.textMuted; font.pixelSize: 8 }
            Button {
                text: "Faixas 1–8"
                onClicked: appWindow.currentBank = 0
                palette.buttonText: appWindow.currentBank === 0 ? appWindow.theme.textStrong : appWindow.textMuted
                background: Rectangle {
                    radius: 6
                    color: appWindow.currentBank === 0 ? appWindow.theme.buttonBg : appWindow.panel
                    border.color: appWindow.currentBank === 0 ? appWindow.theme.buttonBorder : appWindow.line
                }
            }
            Button {
                text: "Faixas 9–16"
                onClicked: appWindow.currentBank = 1
                palette.buttonText: appWindow.currentBank === 1 ? appWindow.theme.textStrong : appWindow.textMuted
                background: Rectangle {
                    radius: 6
                    color: appWindow.currentBank === 1 ? appWindow.theme.buttonBg : appWindow.panel
                    border.color: appWindow.currentBank === 1 ? appWindow.theme.buttonBorder : appWindow.line
                }
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "Selecione MIDI 1–16 ou Todos em cada faixa"
                color: appWindow.textMuted
                font.pixelSize: 9
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            Repeater {
                // Modelo numérico mantém os delegates vivos durante alterações de
                // volume/pan. O array retornado por tracks.slice() era recriado a
                // cada tracksChanged e interrompia o arraste dos controles.
                model: Math.max(0, Math.min(8,
                    studio.tracks.length - appWindow.currentBank * 8))
                delegate: MidiTrackStrip {
                    required property int index
                    trackIndex: appWindow.currentBank * 8 + index
                    trackData: studio.tracks[trackIndex]
                    studio: root.studio
                    theme: root.theme
                    onSelected: root.selectTrack(trackIndex)
                    onAssignInstrument: (trackIndex, soundFont) => {
                        root.selectTrack(trackIndex)
                        appWindow.currentPresetTrack = trackIndex
                        appWindow.currentPresetSoundFont = soundFont
                        appWindow.openPresetDialog()
                    }
                }
            }

            Frame {
                Layout.preferredWidth: 78
                Layout.fillHeight: true
                padding: 5
                background: Rectangle { color: appWindow.theme.masterBg; radius: 9; border.color: appWindow.accent }

                ColumnLayout {
                    anchors.fill: parent
                    Label {
                        text: "MASTER"
                        color: appWindow.theme.masterText
                        font.pixelSize: 10
                        font.bold: true
                        Layout.alignment: Qt.AlignHCenter
                    }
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
                    Button {
                        text: "PANIC"
                        Layout.fillWidth: true
                        onClicked: studio.panic()
                        palette.buttonText: appWindow.theme.dangerText
                        background: Rectangle { color: appWindow.theme.dangerBg; radius: 5; border.color: appWindow.theme.dangerBorder }
                    }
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
            Label {
                text: "Mute por instrumento · Solo por faixa ou instrumento · Sends em dois níveis"
                color: appWindow.textMuted
                font.pixelSize: 9
            }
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
