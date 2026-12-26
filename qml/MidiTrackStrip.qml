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
    signal replaceInstrument(int trackIndex, int layerIndex, string soundFont)
    signal selected()
    property bool editingName: false

    Layout.fillHeight: true
    Layout.minimumWidth: 150
    padding: 7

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
        spacing: 3

        Rectangle {
            Layout.fillWidth: true
            height: 4
            radius: 2
            color: root.trackColors[root.trackIndex % root.trackColors.length]
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Label {
                visible: !nameEditor.visible
                text: root.trackData.name
                color: root.theme.textMain
                font.pixelSize: 13
                font.bold: true
                elide: Text.ElideRight
                Layout.fillWidth: true
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.selected()
                    onDoubleClicked: {
                        root.editingName = true
                        nameEditor.text = root.trackData.name
                        nameEditor.forceActiveFocus()
                    }
                }
            }
            TextField {
                id: nameEditor
                visible: root.editingName
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                maximumLength: 32
                font.pixelSize: 12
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
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                Layout.maximumHeight: 26
                padding: 0
                font.pixelSize: 14
                ToolTip.visible: hovered
                ToolTip.text: "Selecionar esta faixa"
                onClicked: root.selected()
            }
        }

        ComboBox {
            id: midiInput
            Layout.fillWidth: true
            Layout.preferredHeight: 26
            font.pixelSize: 11
            model: ["Todos", "MIDI 1", "MIDI 2", "MIDI 3", "MIDI 4", "MIDI 5", "MIDI 6", "MIDI 7",
                    "MIDI 8", "MIDI 9", "MIDI 10", "MIDI 11", "MIDI 12", "MIDI 13", "MIDI 14",
                    "MIDI 15", "MIDI 16"]
            currentIndex: root.trackData.midiChannel + 1
            onActivated: {
                root.selected()
                root.studio.setTrackMidiChannel(root.trackIndex, currentIndex - 1)
            }
            background: Rectangle {
                implicitHeight: 26
                color: root.theme.surfaceDeep
                radius: 5
                border.color: midiInput.visualFocus ? root.theme.accent : root.theme.line
                border.width: midiInput.visualFocus ? 2 : 1
            }
            ToolTip.visible: hovered
            ToolTip.text: "Canal de entrada MIDI desta faixa"
        }

        StudioKnob {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 60
            Layout.preferredHeight: 64
            caption: "PAN"
            suffix: ""
            resetValue: 50
            theme: root.theme
            value: root.trackData.pan * 100
            onMoved: { root.selected(); root.studio.setTrackPan(root.trackIndex, value / 100.0) }
            onResetRequested: root.studio.setTrackPan(root.trackIndex, 0.5)
        }

        Frame {
            id: instrumentPanel
            Layout.fillWidth: true
            Layout.preferredHeight: 48
            Layout.minimumHeight: 48
            padding: 3
            background: Rectangle {
                color: root.theme.surfaceDeep
                radius: 6
                border.color: root.theme.line
            }

            RowLayout {
                anchors.fill: parent
                spacing: 4

                ListView {
                    id: layerList
                    visible: root.trackData.layers.length > 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 2
                    model: root.trackData.layers
                    activeFocusOnTab: true

                    ScrollBar.vertical: ScrollBar {
                        policy: root.trackData.layers.length > 1
                                ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
                        width: 7
                        contentItem: Rectangle {
                            radius: 3
                            color: parent.pressed ? root.theme.accent : root.theme.lineSoft
                        }
                    }

                    delegate: Item {
                        id: layerDelegate
                        required property var modelData
                        required property int index
                        width: Math.max(0, ListView.view.width -
                            (root.trackData.layers.length > 1 ? 12 : 4))
                        height: 40

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: {
                                root.selected()
                                instrumentPopup.layerIndex = layerDelegate.index
                                instrumentPopup.open()
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: 5
                            color: root.theme.surfaceRaised
                            border.color: instrumentPopup.visible &&
                                          instrumentPopup.layerIndex === layerDelegate.index
                                          ? root.theme.accent : root.theme.line
                        }

                        ColumnLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 7
                            anchors.rightMargin: 4
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Rectangle {
                                    width: 7
                                    height: 7
                                    radius: 4
                                    color: layerDelegate.modelData.muted ? root.theme.danger :
                                           (layerDelegate.modelData.solo ? root.theme.accent : root.theme.success)
                                }

                                Label {
                                    text: layerDelegate.modelData.preset
                                    color: layerDelegate.modelData.muted
                                           ? root.theme.textMuted : root.theme.textMain
                                    font.pixelSize: 11
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    HoverHandler { id: presetNameHover }
                                    ToolTip.visible: presetNameHover.hovered
                                    ToolTip.text: layerDelegate.modelData.preset
                                }

                                ToolButton {
                                    text: "✎"
                                    padding: 1
                                    font.pixelSize: 12
                                    ToolTip.visible: hovered
                                    ToolTip.text: "Editar instrumento"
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
                                    width: Math.max(3, parent.width *
                                        (layerDelegate.modelData.highKey -
                                         layerDelegate.modelData.lowKey + 1) / 128)
                                    height: parent.height
                                    radius: 1
                                    color: root.trackColors[root.trackIndex % root.trackColors.length]
                                }
                            }
                        }

                    }
                }

                Button {
                    visible: root.trackData.layers.length > 0
                    Layout.preferredWidth: 31
                    Layout.minimumWidth: 31
                    Layout.fillHeight: true
                    text: "+"
                    font.pixelSize: 18
                    palette.buttonText: root.theme.accent
                    onClicked: {
                        root.selected()
                        root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                    }
                    background: Rectangle {
                        color: root.theme.surface
                        radius: 5
                        border.color: parent.visualFocus ? root.theme.textStrong : root.theme.accentBorder
                        border.width: parent.visualFocus ? 2 : 1
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Adicionar outra camada de instrumento"
                }

                Button {
                    visible: root.trackData.layers.length === 0
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    text: "＋  Adicionar instrumento"
                    font.pixelSize: 11
                    palette.buttonText: root.theme.textSoft
                    onClicked: {
                        root.selected()
                        root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                    }
                    background: Rectangle {
                        color: root.theme.surface
                        radius: 5
                        border.color: parent.visualFocus ? root.theme.accent : root.theme.lineStrong
                        border.width: parent.visualFocus ? 2 : 1
                    }
                }
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: root.theme.line }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 3
            RowLayout {
                Layout.fillWidth: true
                Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 10; font.bold: true }
                Slider {
                    id: reverbSlider
                    Layout.fillWidth: true
                    implicitHeight: 16
                    from: 0
                    to: 127
                    value: root.trackData.reverbSend
                    onMoved: { root.selected(); root.studio.setTrackReverbSend(root.trackIndex, Math.round(value)) }
                    handle: Rectangle {
                        width: 14
                        height: 14
                        radius: 4
                        x: reverbSlider.leftPadding + reverbSlider.visualPosition * (reverbSlider.availableWidth - width)
                        y: reverbSlider.topPadding + (reverbSlider.availableHeight - height) / 2
                        color: root.theme.accent
                        border.color: root.theme.textStrong
                    }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Reverb da faixa: " + Math.round(value)
                }
                Label { text: Math.round(root.trackData.reverbSend); color: root.theme.textMain; font.pixelSize: 10; font.family: root.theme.technicalFont }
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 10; font.bold: true }
                Slider {
                    id: chorusSlider
                    Layout.fillWidth: true
                    implicitHeight: 18
                    from: 0
                    to: 127
                    value: root.trackData.chorusSend
                    onMoved: { root.selected(); root.studio.setTrackChorusSend(root.trackIndex, Math.round(value)) }
                    handle: Rectangle {
                        width: 14
                        height: 14
                        radius: 4
                        x: chorusSlider.leftPadding + chorusSlider.visualPosition * (chorusSlider.availableWidth - width)
                        y: chorusSlider.topPadding + (chorusSlider.availableHeight - height) / 2
                        color: root.theme.accent
                        border.color: root.theme.textStrong
                    }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Chorus da faixa: " + Math.round(value)
                }
                Label { text: Math.round(root.trackData.chorusSend); color: root.theme.textMain; font.pixelSize: 10; font.family: root.theme.technicalFont }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Button {
                Layout.fillWidth: true
                Layout.preferredHeight: 27
                Layout.maximumHeight: 27
                Layout.minimumHeight: 27
                text: root.trackData.muted ? "M ●" : "M"
                font.pixelSize: 11
                onClicked: { root.selected(); root.studio.setTrackMute(root.trackIndex, !root.trackData.muted) }
                palette.buttonText: root.trackData.muted ? root.theme.textStrong : root.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: root.trackData.muted ? root.theme.dangerBg : root.theme.surfaceRaised
                    border.color: parent.visualFocus ? root.theme.textStrong :
                                  (root.trackData.muted ? root.theme.danger : root.theme.line)
                    border.width: parent.visualFocus ? 2 : 1
                }
                ToolTip.visible: hovered
                ToolTip.text: "Mute da faixa"
            }
            Button {
                Layout.fillWidth: true
                Layout.minimumHeight: 27
                text: root.trackData.solo ? "S ●" : "S"
                font.pixelSize: 11
                onClicked: { root.selected(); root.studio.setTrackSolo(root.trackIndex, !root.trackData.solo) }
                palette.buttonText: root.trackData.solo ? root.theme.textStrong : root.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: root.trackData.solo ? root.theme.soloBg : root.theme.surfaceRaised
                    border.color: parent.visualFocus ? root.theme.textStrong :
                                  (root.trackData.solo ? root.theme.accent : root.theme.line)
                    border.width: parent.visualFocus ? 2 : 1
                }
                ToolTip.visible: hovered
                ToolTip.text: "Solo exclusivo da faixa"
            }
            Button {
                Layout.fillWidth: true
                Layout.minimumHeight: 27
                text: "PANIC"
                font.pixelSize: 9
                onClicked: { root.selected(); root.studio.panicTrack(root.trackIndex) }
                palette.buttonText: root.theme.dangerText
                background: Rectangle {
                    color: root.theme.dangerBg
                    radius: 5
                    border.color: parent.visualFocus ? root.theme.textStrong : root.theme.dangerBorder
                    border.width: parent.visualFocus ? 2 : 1
                }
                ToolTip.visible: hovered
                ToolTip.text: "Pânico: interromper notas desta faixa"
            }
        }

        Label {
            text: "VOLUME"
            color: root.theme.textMuted
            font.pixelSize: 10
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            spacing: 2
            StudioFader {
                id: trackFader
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredHeight: 120
                Layout.maximumHeight: 120
                compact: true
                showDbScale: true
                theme: root.theme
                caption: root.trackData.name
                value: root.trackData.volume * 127
                onMoved: { root.selected(); root.studio.setTrackVolume(root.trackIndex, value / 127.0) }
                onExactValueEdited: value => root.studio.setTrackVolume(root.trackIndex, value / 127.0)
            }
        }
        Label {
            text: Math.round(root.trackData.volume * 127)
            color: root.theme.textMain
            font.pixelSize: 12
            font.family: root.theme.technicalFont
            Layout.preferredHeight: 15
            Layout.maximumHeight: 15
            Layout.alignment: Qt.AlignHCenter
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
        onRequestReplacePreset: (trackIndex, layerIndex, soundFont) =>
            root.replaceInstrument(trackIndex, layerIndex, soundFont)
    }
}
