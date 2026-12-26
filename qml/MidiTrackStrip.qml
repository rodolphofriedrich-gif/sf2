import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: root
    required property int trackIndex
    required property var trackData
    required property var studio
    required property var theme
    signal assignInstrument(int trackIndex, string soundFont)
    signal selected()
    property bool editingName: false

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 98
    padding: 5

    readonly property var trackColors: [
        "#D6A34A", "#63A6A0", "#8C91D2", "#C87979",
        "#91AD69", "#B78BC7", "#D08B56", "#6FA1C8"
    ]

    background: Rectangle {
        color: root.theme.surface
        radius: 9
        border.color: root.theme.line
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 4

        Rectangle {
            Layout.fillWidth: true
            height: 4
            radius: 2
            color: root.trackColors[root.trackIndex % root.trackColors.length]
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                visible: !nameEditor.visible
                text: root.trackData.name
                color: root.theme.textMain
                font.pixelSize: 10
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.selected()
                    onDoubleClicked: {
                        root.editingName = true
                        nameEditor.text = root.trackData.name
                    }
                }
            }
            TextField {
                id: nameEditor
                visible: root.editingName
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                maximumLength: 32
                font.pixelSize: 9
                text: root.trackData.name
                onAccepted: {
                    root.studio.setTrackName(root.trackIndex, text)
                    root.editingName = false
                }
                onEditingFinished: {
                    if (root.editingName) {
                        root.studio.setTrackName(root.trackIndex, text)
                        root.editingName = false
                    }
                }
            }
            ToolButton {
                text: "⋯"
                padding: 1
                font.pixelSize: 12
                ToolTip.visible: hovered
                ToolTip.text: "Selecionar esta faixa"
                onClicked: root.selected()
            }
        }


        ComboBox {
            id: midiInput
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            font.pixelSize: 8
            model: ["Todos", "MIDI 1", "MIDI 2", "MIDI 3", "MIDI 4", "MIDI 5", "MIDI 6", "MIDI 7",
                    "MIDI 8", "MIDI 9", "MIDI 10", "MIDI 11", "MIDI 12", "MIDI 13", "MIDI 14",
                    "MIDI 15", "MIDI 16"]
            currentIndex: root.trackData.midiChannel + 1
            onActivated: {
                root.selected()
                root.studio.setTrackMidiChannel(root.trackIndex, currentIndex - 1)
            }
        }

        StudioKnob {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 58
            Layout.preferredHeight: 76
            caption: "PAN"
            suffix: ""
            resetValue: 50
            theme: root.theme
            value: root.trackData.pan * 100
            onMoved: { root.selected(); root.studio.setTrackPan(root.trackIndex, value / 100.0) }
            onResetRequested: root.studio.setTrackPan(root.trackIndex, 0.5)
        }

        Button {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            text: "+ Instrumento"
            font.pixelSize: 9
            onClicked: {
                root.selected()
                root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
            }
            palette.buttonText: root.theme.textStrong
            background: Rectangle { color: root.theme.buttonBg; radius: 6; border.color: root.theme.buttonBorder }
        }

        ListView {
            id: layerList
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(145, contentHeight)
            Layout.minimumHeight: 0
            visible: root.trackData.layers.length > 0
            clip: true
            spacing: 4
            model: root.trackData.layers

            delegate: Item {
                id: layerDelegate
                required property var modelData
                required property int index
                width: ListView.view.width
                height: 34

                Rectangle {
                    anchors.fill: parent
                    radius: 5
                    color: root.theme.surfaceRaised
                    border.color: instrumentPopup.visible && instrumentPopup.layerIndex === index
                                  ? root.theme.accent : root.theme.line
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 5
                    anchors.rightMargin: 4
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 3
                        Rectangle {
                            width: 6
                            height: 6
                            radius: 3
                            color: layerDelegate.modelData.muted ? root.theme.danger :
                                   (layerDelegate.modelData.solo ? root.theme.accent : root.theme.success)
                        }
                        Label {
                            text: layerDelegate.modelData.preset
                            color: layerDelegate.modelData.muted ? root.theme.textMuted : root.theme.textMain
                            font.pixelSize: 8
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        ToolButton {
                            text: "⋯"
                            padding: 0
                            font.pixelSize: 11
                            onClicked: {
                                root.selected()
                                instrumentPopup.layerIndex = layerDelegate.index
                                instrumentPopup.open()
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        height: 3
                        radius: 1
                        color: root.theme.surfaceDeep
                        Rectangle {
                            x: parent.width * layerDelegate.modelData.lowKey / 128
                            width: Math.max(3, parent.width * (layerDelegate.modelData.highKey - layerDelegate.modelData.lowKey + 1) / 128)
                            height: parent.height
                            radius: 1
                            color: root.trackColors[root.trackIndex % root.trackColors.length]
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton
                    onClicked: {
                        root.selected()
                        instrumentPopup.layerIndex = layerDelegate.index
                        instrumentPopup.open()
                    }
                }
            }
        }

        Label {
            visible: root.trackData.layers.length === 0
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            text: "Nenhum\ninstrumento"
            color: root.theme.textMuted
            font.pixelSize: 8
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: root.theme.line }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            RowLayout {
                Layout.fillWidth: true
                Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 7 }
                Slider {
                    Layout.fillWidth: true
                    implicitHeight: 13
                    from: 0
                    to: 127
                    value: root.trackData.reverbSend
                    onMoved: { root.selected(); root.studio.setTrackReverbSend(root.trackIndex, Math.round(value)) }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Reverb da faixa: " + Math.round(value)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 7 }
                Slider {
                    Layout.fillWidth: true
                    implicitHeight: 13
                    from: 0
                    to: 127
                    value: root.trackData.chorusSend
                    onMoved: { root.selected(); root.studio.setTrackChorusSend(root.trackIndex, Math.round(value)) }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Chorus da faixa: " + Math.round(value)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            Button {
                Layout.fillWidth: true
                text: root.trackData.muted ? "M●" : "M"
                font.pixelSize: 9
                onClicked: { root.selected(); root.studio.setTrackMute(root.trackIndex, !root.trackData.muted) }
                palette.buttonText: root.trackData.muted ? root.theme.textStrong : root.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: root.trackData.muted ? root.theme.dangerBg : root.theme.surfaceRaised
                    border.color: root.trackData.muted ? root.theme.danger : root.theme.line
                }
                ToolTip.visible: hovered
                ToolTip.text: "Mute da faixa"
            }
            Button {
                Layout.fillWidth: true
                text: root.trackData.solo ? "S●" : "S"
                font.pixelSize: 9
                onClicked: { root.selected(); root.studio.setTrackSolo(root.trackIndex, !root.trackData.solo) }
                palette.buttonText: root.trackData.solo ? root.theme.textStrong : root.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: root.trackData.solo ? root.theme.soloBg : root.theme.surfaceRaised
                    border.color: root.trackData.solo ? root.theme.accent : root.theme.line
                }
                ToolTip.visible: hovered
                ToolTip.text: "Solo exclusivo da faixa"
            }
            Button {
                Layout.fillWidth: true
                text: "!"
                font.pixelSize: 9
                onClicked: { root.selected(); root.studio.panicTrack(root.trackIndex) }
                palette.buttonText: root.theme.dangerText
                background: Rectangle { color: root.theme.dangerBg; radius: 5; border.color: root.theme.dangerBorder }
                ToolTip.visible: hovered
                ToolTip.text: "Pânico apenas nesta faixa"
            }
        }

        Label { text: "VOLUME"; color: root.theme.textMuted; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }
        StudioFader {
            id: trackFader
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignHCenter
            compact: true
            theme: root.theme
            value: root.trackData.volume * 127
            onMoved: { root.selected(); root.studio.setTrackVolume(root.trackIndex, value / 127.0) }
        }
        Label {
            text: Math.round(root.trackData.volume * 127)
            color: root.theme.textMain
            font.pixelSize: 10
            Layout.alignment: Qt.AlignHCenter
        }
        Label {
            text: root.trackData.name
            color: root.trackColors[root.trackIndex % root.trackColors.length]
            font.pixelSize: 8
            Layout.alignment: Qt.AlignHCenter
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }

    InstrumentLayerPopup {
        id: instrumentPopup
        studio: root.studio
        theme: root.theme
        trackIndex: root.trackIndex
        trackName: root.trackData.name
        layerIndex: -1
        trackData: root.trackData
    }
}
