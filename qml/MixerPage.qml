import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme

    property int selectedTrackIndex: studio.tracks.length > 0
                                     ? Math.max(0, Math.min(studio.lastSelectedTrackIndex,
                                                            studio.tracks.length - 1)) : -1
    property int selectedLayerIndex: studio.lastSelectedLayerIndex
    property bool showKeyboard: false
    property int keyboardChannel: 0

    ListModel { id: tracksMirror }

    function syncTracksMirror() {
        const data = studio.tracks
        if (tracksMirror.count !== data.length) {
            tracksMirror.clear()
            for (let i = 0; i < data.length; ++i) {
                const t = data[i]
                tracksMirror.append({
                    "id": t.id,
                    "name": t.name,
                    "midiChannel": t.midiChannel,
                    "volume": t.volume,
                    "pan": t.pan,
                    "muted": t.muted,
                    "solo": t.solo,
                    "reverbSend": t.reverbSend,
                    "chorusSend": t.chorusSend,
                    "layerCount": t.layerCount
                })
            }
            return
        }
        for (let i = 0; i < data.length; ++i) {
            const t = data[i]
            tracksMirror.setProperty(i, "id", t.id)
            tracksMirror.setProperty(i, "name", t.name)
            tracksMirror.setProperty(i, "midiChannel", t.midiChannel)
            tracksMirror.setProperty(i, "volume", t.volume)
            tracksMirror.setProperty(i, "pan", t.pan)
            tracksMirror.setProperty(i, "muted", t.muted)
            tracksMirror.setProperty(i, "solo", t.solo)
            tracksMirror.setProperty(i, "reverbSend", t.reverbSend)
            tracksMirror.setProperty(i, "chorusSend", t.chorusSend)
            tracksMirror.setProperty(i, "layerCount", t.layerCount)
        }
    }

    function restoreSavedUiState() {
        if (studio.tracks.length === 0) {
            selectedTrackIndex = -1
            selectedLayerIndex = 0
            return
        }
        selectedTrackIndex = Math.max(0, Math.min(studio.lastSelectedTrackIndex,
                                                  studio.tracks.length - 1))
        const layers = studio.tracks[selectedTrackIndex].layers
        selectedLayerIndex = layers.length > 0
                             ? Math.max(0, Math.min(studio.lastSelectedLayerIndex, layers.length - 1))
                             : 0
        appWindow.currentPresetTrack = selectedTrackIndex
    }

    onSelectedTrackIndexChanged: {
        if (studio.engineRunning)
            studio.saveUiState(appWindow.activeInspectorModule, selectedTrackIndex, selectedLayerIndex)
    }
    onSelectedLayerIndexChanged: {
        if (studio.engineRunning)
            studio.saveUiState(appWindow.activeInspectorModule, selectedTrackIndex, selectedLayerIndex)
    }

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

    function duplicateSelectedTrack() {
        if (selectedTrackIndex < 0 || studio.tracks.length >= 16)
            return
        const oldIndex = selectedTrackIndex
        studio.duplicateTrack(oldIndex)
        if (studio.tracks.length > oldIndex + 1)
            selectTrack(oldIndex + 1)
    }

    function removeSelectedTrack() {
        if (selectedTrackIndex < 0 || studio.tracks.length <= 1)
            return
        studio.removeTrack(selectedTrackIndex)
        selectedTrackIndex = Math.max(0, Math.min(selectedTrackIndex, studio.tracks.length - 1))
    }

    Connections {
        target: root.studio
        function onTracksChanged() {
            root.syncTracksMirror()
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
        function onSessionUiStateChanged() { root.restoreSavedUiState() }
    }

    Component.onCompleted: {
        syncTracksMirror()
        if (studio.tracks.length > 0)
            restoreSavedUiState()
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
            Button {
                text: "↺ Reset mix"
                Layout.preferredHeight: 27
                font.pixelSize: 10
                onClicked: studio.resetMixer()
                palette.buttonText: appWindow.textMain
                ToolTip.visible: hovered
                ToolTip.text: "Restaurar volumes, pan, mute, solo e envios de todas as faixas e camadas"
            }
            Label {
                text: studio.tracks.length + " / 16"
                color: appWindow.textMuted
                font.pixelSize: 11
                font.family: appWindow.theme.technicalFont
            }
            Item { Layout.fillWidth: true }
        }

        ListView {
            id: trackList
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            bottomMargin: 18
            model: tracksMirror
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: StudioScrollBar { theme: appWindow.theme }

            delegate: MidiTrackStrip {
                required property int index
                required property int id
                required property string name
                required property int midiChannel
                required property real volume
                required property real pan
                required property bool muted
                required property bool solo
                required property int reverbSend
                required property int chorusSend
                required property int layerCount

                width: ListView.view.width - 10
                height: 172
                trackIndex: index
                trackData: ({
                    "id": id,
                    "name": name,
                    "midiChannel": midiChannel,
                    "volume": volume,
                    "pan": pan,
                    "muted": muted,
                    "solo": solo,
                    "reverbSend": reverbSend,
                    "chorusSend": chorusSend,
                    "layerCount": layerCount
                })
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


    }
}
