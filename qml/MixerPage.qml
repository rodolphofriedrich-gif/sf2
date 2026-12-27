import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme

    property int selectedTrackIndex: studio.tracks.length > 0 ? 0 : -1
    property int selectedLayerIndex: 0
    property bool showKeyboard: false
    property int keyboardChannel: 0

    function selectTrack(index) {
        if (index < 0 || index >= studio.tracks.length)
            return
        if (selectedTrackIndex !== index) {
            selectedTrackIndex = index
            selectedLayerIndex = 0
        }
        appWindow.currentPresetTrack = index
    }

    function addTrack() {
        const index = studio.addTrack()
        if (index >= 0) {
            selectTrack(index)
            trackList.positionViewAtEnd()
        }
    }

    Connections {
        target: root.studio
        function onTracksChanged() {
            if (root.studio.tracks.length === 0) {
                root.selectedTrackIndex = -1
                root.selectedLayerIndex = 0
            } else {
                root.selectedTrackIndex = Math.max(0, Math.min(
                    root.selectedTrackIndex, root.studio.tracks.length - 1))
                const layers = root.studio.tracks[root.selectedTrackIndex].layers
                root.selectedLayerIndex = Math.max(0, Math.min(
                    root.selectedLayerIndex, Math.max(0, layers.length - 1)))
            }
        }
    }

    Component.onCompleted: {
        if (studio.tracks.length > 0)
            selectTrack(Math.max(0, selectedTrackIndex))
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Label {
                text: "TRACK STACK"
                color: appWindow.textMain
                font.pixelSize: 17
                font.bold: true
            }
            Label {
                text: studio.tracks.length + " / 16"
                color: appWindow.textMuted
                font.pixelSize: 11
                font.family: appWindow.theme.technicalFont
            }
            Item { Layout.fillWidth: true }

            Button {
                text: "Reset mix"
                font.pixelSize: 10
                Layout.preferredHeight: 31
                onClicked: studio.resetMixer()
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 5
                    border.color: appWindow.line
                }
            }
            Button {
                text: "Duplicar"
                enabled: root.selectedTrackIndex >= 0 && studio.tracks.length < 16
                font.pixelSize: 10
                Layout.preferredHeight: 31
                onClicked: {
                    const oldIndex = root.selectedTrackIndex
                    studio.duplicateTrack(oldIndex)
                    if (studio.tracks.length > oldIndex + 1)
                        root.selectTrack(oldIndex + 1)
                }
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 5
                    border.color: appWindow.line
                }
            }
            Button {
                text: "Excluir"
                enabled: root.selectedTrackIndex >= 0 && studio.tracks.length > 1
                font.pixelSize: 10
                Layout.preferredHeight: 31
                onClicked: {
                    studio.removeTrack(root.selectedTrackIndex)
                    root.selectedTrackIndex = Math.max(0, Math.min(
                        root.selectedTrackIndex, studio.tracks.length - 1))
                }
                palette.buttonText: appWindow.theme.dangerText
                background: Rectangle {
                    color: appWindow.theme.dangerBg
                    radius: 5
                    border.color: appWindow.theme.dangerBorder
                }
            }
            Button {
                text: "+ Nova faixa"
                enabled: studio.tracks.length < 16
                font.pixelSize: 10
                Layout.preferredHeight: 31
                onClicked: root.addTrack()
                palette.buttonText: appWindow.theme.textStrong
                background: Rectangle {
                    color: appWindow.theme.buttonBg
                    radius: 5
                    border.color: appWindow.theme.buttonBorder
                }
            }
        }

        ListView {
            id: trackList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: studio.tracks
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 8
                contentItem: Rectangle {
                    radius: 4
                    color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                }
            }

            delegate: MidiTrackStrip {
                required property int index
                required property var modelData
                width: ListView.view.width - 10
                height: 128
                trackIndex: index
                trackData: modelData
                studio: root.studio
                theme: root.theme
                isSelected: root.selectedTrackIndex === index
                activeLayerIndex: root.selectedTrackIndex === index ? root.selectedLayerIndex : 0
                onSelected: root.selectTrack(index)
                onLayerSelected: layerIndex => {
                    root.selectTrack(index)
                    root.selectedLayerIndex = layerIndex
                }
                onAssignInstrument: (trackIndex, soundFont) => {
                    root.selectTrack(trackIndex)
                    appWindow.currentPresetTrack = trackIndex
                    appWindow.currentPresetReplace = false
                    appWindow.currentPresetLayerIndex = -1
                    appWindow.currentPresetSoundFont = soundFont
                    appWindow.openPresetDialog()
                }
                onReplaceInstrument: (trackIndex, layerIndex, soundFont) => {
                    root.selectTrack(trackIndex)
                    root.selectedLayerIndex = layerIndex
                    appWindow.openReplacePresetDialog(trackIndex, layerIndex, soundFont)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Button {
                text: root.showKeyboard ? "Ocultar teclado" : "Teclado virtual"
                Layout.preferredHeight: 30
                font.pixelSize: 10
                onClicked: root.showKeyboard = !root.showKeyboard
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 5
                    border.color: appWindow.line
                }
            }
            Label {
                text: "CANAL"
                color: appWindow.textMuted
                font.pixelSize: 9
            }
            ComboBox {
                Layout.preferredWidth: 105
                Layout.preferredHeight: 30
                font.pixelSize: 10
                model: ["Canal 1","Canal 2","Canal 3","Canal 4","Canal 5","Canal 6","Canal 7","Canal 8",
                        "Canal 9","Canal 10","Canal 11","Canal 12","Canal 13","Canal 14","Canal 15","Canal 16"]
                currentIndex: root.keyboardChannel
                onActivated: root.keyboardChannel = currentIndex
                palette.buttonText: appWindow.textMain
            }
            Item { Layout.fillWidth: true }
            Label {
                text: studio.recentMidiEvents.length > 0
                      ? "MIDI " + studio.recentMidiEvents[0].channel + "  ·  " + studio.recentMidiEvents[0].text
                      : "Aguardando atividade MIDI"
                color: studio.recentMidiEvents.length > 0 ? appWindow.accent : appWindow.textMuted
                font.pixelSize: 10
                elide: Text.ElideRight
                Layout.maximumWidth: 280
                Layout.alignment: Qt.AlignVCenter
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
