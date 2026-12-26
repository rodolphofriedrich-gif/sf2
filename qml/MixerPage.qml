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
    readonly property int tracksPerPage: 4
    readonly property int pageCount: Math.max(1, Math.ceil(studio.tracks.length / tracksPerPage))
    readonly property int visibleTrackCount: Math.max(0, Math.min(
        tracksPerPage, studio.tracks.length - appWindow.currentTrackPage * tracksPerPage))

    function selectTrack(index) {
        if (index >= 0 && index < studio.tracks.length)
            selectedTrackIndex = index
    }

    function addTrack() {
        const newIndex = studio.addTrack()
        if (newIndex >= 0) {
            selectedTrackIndex = newIndex
            appWindow.currentTrackPage = Math.floor(newIndex / tracksPerPage)
        }
    }

    Connections {
        target: root.studio
        function onTracksChanged() {
            if (root.studio.tracks.length === 0) {
                root.selectedTrackIndex = -1
                appWindow.currentTrackPage = 0
            } else {
                root.selectedTrackIndex = Math.max(0, Math.min(
                    root.selectedTrackIndex, root.studio.tracks.length - 1))
                appWindow.currentTrackPage = Math.max(0, Math.min(
                    appWindow.currentTrackPage, root.pageCount - 1))
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 9

        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Label {
                text: "MIXER · FAIXAS"
                color: appWindow.textMain
                font.pixelSize: 20
                font.bold: true
            }
            Label {
                text: studio.tracks.length + " / 16 faixas"
                color: appWindow.textMuted
                font.pixelSize: 12
                font.family: appWindow.theme.technicalFont
            }
            Item { Layout.fillWidth: true }

            Button {
                text: "Reset mix"
                Layout.minimumHeight: 34
                font.pixelSize: 11
                onClicked: studio.resetMixer()
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 6
                    border.color: parent.visualFocus ? appWindow.accent : appWindow.line
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
            Button {
                text: "Duplicar"
                Layout.minimumHeight: 34
                font.pixelSize: 11
                enabled: root.selectedTrackIndex >= 0 &&
                         root.selectedTrackIndex < studio.tracks.length &&
                         studio.tracks.length < 16
                onClicked: {
                    studio.duplicateTrack(root.selectedTrackIndex)
                    if (studio.tracks.length > 4)
                        appWindow.currentTrackPage = Math.floor((studio.tracks.length - 1) / root.tracksPerPage)
                    root.selectedTrackIndex = studio.tracks.length - 1
                }
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 6
                    border.color: parent.visualFocus ? appWindow.accent : appWindow.line
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
            Button {
                text: "Excluir"
                Layout.minimumHeight: 34
                font.pixelSize: 11
                enabled: root.selectedTrackIndex >= 0 && studio.tracks.length > 1
                onClicked: {
                    studio.removeTrack(root.selectedTrackIndex)
                    root.selectedTrackIndex = Math.max(0, Math.min(
                        root.selectedTrackIndex, studio.tracks.length - 1))
                }
                palette.buttonText: appWindow.theme.dangerText
                background: Rectangle {
                    color: appWindow.theme.dangerBg
                    radius: 6
                    border.color: parent.visualFocus ? appWindow.accent : appWindow.theme.dangerBorder
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
            Button {
                text: "+ Nova faixa"
                Layout.minimumHeight: 34
                font.pixelSize: 11
                enabled: studio.tracks.length < 16
                onClicked: root.addTrack()
                palette.buttonText: appWindow.theme.textStrong
                background: Rectangle {
                    color: appWindow.theme.buttonBg
                    radius: 6
                    border.color: parent.visualFocus ? appWindow.textStrong : appWindow.theme.buttonBorder
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.pageCount > 1
            spacing: 5
            Label {
                text: "PÁGINA"
                color: appWindow.textMuted
                font.pixelSize: 10
                font.bold: true
            }
            Repeater {
                model: root.pageCount
                delegate: Button {
                    required property int index
                    text: "Faixas " + (index * root.tracksPerPage + 1) + "–" +
                          Math.min(studio.tracks.length, (index + 1) * root.tracksPerPage)
                    Layout.minimumHeight: 31
                    font.pixelSize: 11
                    onClicked: appWindow.currentTrackPage = index
                    palette.buttonText: appWindow.currentTrackPage === index
                                        ? appWindow.theme.textStrong : appWindow.textMuted
                    background: Rectangle {
                        radius: 6
                        color: appWindow.currentTrackPage === index
                               ? appWindow.theme.buttonBg : appWindow.panel
                        border.color: parent.visualFocus ? appWindow.textStrong :
                                      (appWindow.currentTrackPage === index
                                       ? appWindow.theme.buttonBorder : appWindow.line)
                        border.width: parent.visualFocus ? 2 : 1
                    }
                }
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "Quatro faixas por página · mais espaço para controles"
                color: appWindow.textMuted
                font.pixelSize: 11
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 7

            Flickable {
                id: tracksViewport
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: tracksRow.implicitWidth
                contentHeight: height
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.HorizontalFlick

                Row {
                    id: tracksRow
                    height: tracksViewport.height
                    spacing: 8

                    Repeater {
                        // Modelo numérico estável: atualizações de volume não recriam
                        // os delegates e não interrompem o arraste dos faders.
                        model: root.visibleTrackCount
                        delegate: MidiTrackStrip {
                            required property int index
                            trackIndex: appWindow.currentTrackPage * root.tracksPerPage + index
                            width: Math.max(150, Math.min(190,
                                (tracksViewport.width - (root.visibleTrackCount - 1) * tracksRow.spacing) /
                                Math.max(1, root.visibleTrackCount)))
                            height: tracksViewport.height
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
                }

                ScrollBar.horizontal: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    height: 9
                    contentItem: Rectangle {
                        radius: 4
                        color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                    }
                }
            }

            Frame {
                Layout.preferredWidth: 90
                Layout.minimumWidth: 90
                Layout.fillHeight: true
                padding: 6
                background: Rectangle {
                    color: appWindow.theme.masterBg
                    radius: 9
                    border.color: appWindow.accent
                    border.width: 1
                }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 5
                    Label {
                        text: "MASTER"
                        color: appWindow.theme.masterText
                        font.pixelSize: 12
                        font.bold: true
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Item { Layout.fillHeight: true }
                    StudioFader {
                        id: masterFader
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredHeight: 184
                        compact: true
                        showDbScale: true
                        theme: appWindow.theme
                        caption: "Master"
                        value: studio.masterVolume * 127
                        onMoved: studio.setMasterVolume(value / 127.0)
                        onExactValueEdited: value => studio.setMasterVolume(value / 127.0)
                    }
                    Label {
                        text: Math.round(masterFader.value)
                        color: appWindow.theme.masterText
                        font.pixelSize: 13
                        font.family: appWindow.theme.technicalFont
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Label {
                        text: "SAÍDA"
                        color: appWindow.theme.masterText
                        font.pixelSize: 10
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Button {
                        text: "PANIC GLOBAL"
                        Layout.fillWidth: true
                        Layout.minimumHeight: 32
                        font.pixelSize: 9
                        onClicked: studio.panic()
                        palette.buttonText: appWindow.theme.dangerText
                        background: Rectangle {
                            color: appWindow.theme.dangerBg
                            radius: 5
                            border.color: parent.visualFocus ? appWindow.textStrong : appWindow.theme.dangerBorder
                            border.width: parent.visualFocus ? 2 : 1
                        }
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Button {
                text: root.showKeyboard ? "Ocultar teclado" : "Teclado virtual"
                Layout.minimumHeight: 32
                font.pixelSize: 11
                onClicked: root.showKeyboard = !root.showKeyboard
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.panelRaised
                    radius: 6
                    border.color: parent.visualFocus ? appWindow.accent : appWindow.line
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
            Label {
                text: "CANAL DO TECLADO"
                color: appWindow.textMuted
                font.pixelSize: 10
            }
            ComboBox {
                Layout.preferredWidth: 126
                Layout.preferredHeight: 32
                font.pixelSize: 11
                model: ["Canal 1","Canal 2","Canal 3","Canal 4","Canal 5","Canal 6","Canal 7","Canal 8",
                        "Canal 9","Canal 10","Canal 11","Canal 12","Canal 13","Canal 14","Canal 15","Canal 16"]
                id: keyboardChannelSelector
                currentIndex: root.keyboardChannel
                onActivated: root.keyboardChannel = currentIndex
                palette.buttonText: appWindow.textMain
                background: Rectangle {
                    color: appWindow.theme.surfaceDeep
                    radius: 5
                    border.color: keyboardChannelSelector.visualFocus ? appWindow.accent : appWindow.line
                    border.width: keyboardChannelSelector.visualFocus ? 2 : 1
                }
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "Mute por instrumento · Solo por faixa ou instrumento · Sends em dois níveis"
                color: appWindow.textMuted
                font.pixelSize: 11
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
