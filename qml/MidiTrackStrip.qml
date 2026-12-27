import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: root
    required property int trackIndex
    required property var trackData
    required property var studio
    required property var theme
    property bool isSelected: false
    property int activeLayerIndex: 0
    property bool editingName: false

    signal assignInstrument(int trackIndex, string soundFont)
    signal replaceInstrument(int trackIndex, int layerIndex, string soundFont)
    signal selected()
    signal layerSelected(int layerIndex)

    readonly property var trackColors: [
        "#D6A34A", "#63A6A0", "#8C91D2", "#C87979",
        "#91AD69", "#B78BC7", "#D08B56", "#6FA1C8"
    ]
    readonly property color trackColor: trackColors[root.trackIndex % trackColors.length]
    readonly property string latestEventSignature: studio.recentMidiEvents.length > 0
        ? String(studio.recentMidiEvents[0].time) + "|" + String(studio.recentMidiEvents[0].text) : ""
    readonly property bool latestEventMatchesTrack: studio.recentMidiEvents.length > 0 &&
        (trackData.midiChannel === -1 ||
         Number(studio.recentMidiEvents[0].channel) === trackData.midiChannel + 1)
    property bool midiActivityPulse: false

    onLatestEventSignatureChanged: {
        if (latestEventMatchesTrack) {
            midiActivityPulse = true
            activityTimer.restart()
        }
    }

    Timer {
        id: activityTimer
        interval: 170
        repeat: false
        onTriggered: root.midiActivityPulse = false
    }

    padding: 7
    background: Rectangle {
        color: root.isSelected ? root.theme.surfaceSelected : root.theme.surface
        radius: 8
        border.color: root.isSelected ? root.theme.accent : root.theme.line
        border.width: root.isSelected ? 2 : 1
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        onTapped: root.selected()
    }

    Rectangle {
        width: 4
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 4
        radius: 2
        color: root.trackColor
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        spacing: 6

        ColumnLayout {
            Layout.preferredWidth: 75
            Layout.minimumWidth: 65
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                Label {
                    text: ("0" + (root.trackIndex + 1)).slice(-2)
                    color: root.trackColor
                    font.pixelSize: 17
                    font.bold: true
                    font.family: root.theme.technicalFont
                }
                Rectangle {
                    width: 7
                    height: 7
                    radius: 4
                    color: root.midiActivityPulse ? root.theme.success : root.theme.line
                    Behavior on color { ColorAnimation { duration: 90 } }
                    ToolTip.visible: ledHover.hovered
                    ToolTip.text: "Atividade MIDI recente nesta faixa"
                    HoverHandler { id: ledHover }
                }
                ToolButton {
                    text: "⋯"
                    Layout.preferredWidth: 24
                    Layout.preferredHeight: 23
                    padding: 0
                    font.pixelSize: 14
                    onClicked: root.selected()
                    ToolTip.visible: hovered
                    ToolTip.text: "Selecionar faixa"
                }
            }

            TextField {
                id: nameEditor
                visible: root.editingName
                Layout.fillWidth: true
                Layout.preferredHeight: 27
                maximumLength: 32
                font.pixelSize: 10
                text: root.trackData.name
                onAccepted: {
                    root.studio.setTrackName(root.trackIndex, text.trim())
                    root.editingName = false
                }
                onEditingFinished: {
                    if (root.editingName) {
                        root.studio.setTrackName(root.trackIndex, text.trim())
                        root.editingName = false
                    }
                }
            }
            Label {
                visible: !root.editingName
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
                        nameEditor.forceActiveFocus()
                    }
                }
            }
        }

        ComboBox {
            id: midiInput
            Layout.preferredWidth: 82
            Layout.minimumWidth: 72
            Layout.preferredHeight: 30
            font.pixelSize: 10
            model: ["Todos", "MIDI 1", "MIDI 2", "MIDI 3", "MIDI 4", "MIDI 5", "MIDI 6", "MIDI 7",
                    "MIDI 8", "MIDI 9", "MIDI 10", "MIDI 11", "MIDI 12", "MIDI 13", "MIDI 14",
                    "MIDI 15", "MIDI 16"]
            currentIndex: root.trackData.midiChannel + 1
            onActivated: {
                root.selected()
                root.studio.setTrackMidiChannel(root.trackIndex, currentIndex - 1)
            }
            palette.buttonText: root.theme.textMain
            background: Rectangle {
                color: root.theme.surfaceDeep
                radius: 5
                border.color: midiInput.visualFocus ? root.theme.accent : root.theme.line
            }
            ToolTip.visible: hovered
            ToolTip.text: "Canal MIDI recebido por esta faixa"
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 115
            spacing: 4
            Label {
                text: "INSTRUMENTO · " + root.trackData.layers.length + " CAMADA(S)"
                color: root.theme.textMuted
                font.pixelSize: 8
                font.bold: true
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 4
                ComboBox {
                    id: layerSelector
                    visible: root.trackData.layers.length > 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 31
                    model: root.trackData.layers.map(function(layer) { return layer.preset })
                    currentIndex: Math.max(0, Math.min(root.activeLayerIndex,
                                                       Math.max(0, root.trackData.layers.length - 1)))
                    font.pixelSize: 10
                    onActivated: {
                        root.selected()
                        root.layerSelected(currentIndex)
                    }
                    palette.buttonText: root.theme.textMain
                    background: Rectangle {
                        color: root.theme.surfaceDeep
                        radius: 5
                        border.color: layerSelector.visualFocus ? root.theme.accent : root.theme.line
                    }
                }
                Button {
                    visible: root.trackData.layers.length > 0
                    text: "+"
                    Layout.preferredWidth: 30
                    Layout.preferredHeight: 31
                    font.pixelSize: 16
                    onClicked: {
                        root.selected()
                        root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                    }
                    palette.buttonText: root.theme.accent
                    background: Rectangle {
                        color: root.theme.surfaceRaised
                        radius: 5
                        border.color: root.theme.accentBorder
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Adicionar camada ao instrumento"
                }
                Button {
                    visible: root.trackData.layers.length === 0
                    Layout.fillWidth: true
                    Layout.preferredHeight: 31
                    text: "＋ Adicionar instrumento"
                    font.pixelSize: 10
                    onClicked: {
                        root.selected()
                        root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                    }
                    palette.buttonText: root.theme.textMuted
                    background: Rectangle {
                        color: root.theme.surfaceDeep
                        radius: 5
                        border.color: root.theme.lineStrong
                    }
                }
                ToolButton {
                    visible: root.trackData.layers.length > 0
                    text: "✎"
                    Layout.preferredWidth: 27
                    Layout.preferredHeight: 29
                    padding: 0
                    onClicked: {
                        root.selected()
                        instrumentPopup.layerIndex = Math.max(0, Math.min(
                            root.activeLayerIndex, root.trackData.layers.length - 1))
                        instrumentPopup.open()
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Abrir editor avançado da camada"
                }
            }
            Label {
                visible: root.trackData.layers.length > 0
                text: root.trackData.layers.length > 0
                      ? root.trackData.layers[Math.max(0, Math.min(
                            root.activeLayerIndex, root.trackData.layers.length - 1))].soundFont
                      : ""
                color: root.theme.textMuted
                font.pixelSize: 8
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 61
            Layout.minimumWidth: 55
            spacing: 0
            StudioKnob {
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 56
                Layout.preferredHeight: 60
                caption: "PAN"
                suffix: ""
                resetValue: 50
                theme: root.theme
                value: root.trackData.pan * 100
                onMoved: {
                    root.selected()
                    root.studio.setTrackPan(root.trackIndex, value / 100.0)
                }
                onResetRequested: root.studio.setTrackPan(root.trackIndex, 0.5)
            }
            Label {
                text: root.trackData.pan < 0.48
                      ? "L" + Math.round((0.5 - root.trackData.pan) * 200)
                      : (root.trackData.pan > 0.52
                         ? "R" + Math.round((root.trackData.pan - 0.5) * 200) : "C (0)")
                color: root.theme.textMuted
                font.pixelSize: 9
                font.family: root.theme.technicalFont
                Layout.alignment: Qt.AlignHCenter
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 104
            Layout.minimumWidth: 90
            spacing: 3
            Label { text: "ENVIOS"; color: root.theme.textMuted; font.pixelSize: 8; font.bold: true }
            RowLayout {
                spacing: 3
                Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 9; Layout.preferredWidth: 24 }
                Slider {
                    id: reverbSlider
                    Layout.fillWidth: true
                    implicitHeight: 17
                    from: 0
                    to: 127
                    value: root.trackData.reverbSend
                    onMoved: {
                        root.selected()
                        root.studio.setTrackReverbSend(root.trackIndex, Math.round(value))
                    }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Reverb " + Math.round(value)
                }
                Label {
                    text: Math.round(root.trackData.reverbSend)
                    color: root.theme.textMain
                    font.pixelSize: 9
                    font.family: root.theme.technicalFont
                }
            }
            RowLayout {
                spacing: 3
                Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 9; Layout.preferredWidth: 24 }
                Slider {
                    id: chorusSlider
                    Layout.fillWidth: true
                    implicitHeight: 17
                    from: 0
                    to: 127
                    value: root.trackData.chorusSend
                    onMoved: {
                        root.selected()
                        root.studio.setTrackChorusSend(root.trackIndex, Math.round(value))
                    }
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Chorus " + Math.round(value)
                }
                Label {
                    text: Math.round(root.trackData.chorusSend)
                    color: root.theme.textMain
                    font.pixelSize: 9
                    font.family: root.theme.technicalFont
                }
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 77
            Layout.minimumWidth: 68
            spacing: 4
            RowLayout {
                spacing: 3
                Button {
                    text: root.trackData.muted ? "M●" : "M"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 25
                    padding: 0
                    font.pixelSize: 10
                    onClicked: {
                        root.selected()
                        root.studio.setTrackMute(root.trackIndex, !root.trackData.muted)
                    }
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
                    text: root.trackData.solo ? "S●" : "S"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 25
                    padding: 0
                    font.pixelSize: 10
                    onClicked: {
                        root.selected()
                        root.studio.setTrackSolo(root.trackIndex, !root.trackData.solo)
                    }
                    palette.buttonText: root.trackData.solo ? root.theme.textStrong : root.theme.textMuted
                    background: Rectangle {
                        radius: 5
                        color: root.trackData.solo ? root.theme.soloBg : root.theme.surfaceRaised
                        border.color: root.trackData.solo ? root.theme.accent : root.theme.line
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Solo exclusivo da faixa"
                }
            }
            Button {
                text: "PANIC"
                Layout.fillWidth: true
                Layout.preferredHeight: 26
                padding: 0
                font.pixelSize: 8
                onClicked: {
                    root.selected()
                    root.studio.panicTrack(root.trackIndex)
                }
                palette.buttonText: root.theme.dangerText
                background: Rectangle {
                    color: root.theme.dangerBg
                    radius: 5
                    border.color: root.theme.dangerBorder
                }
                ToolTip.visible: hovered
                ToolTip.text: "Interromper as notas desta faixa"
            }
        }

        ColumnLayout {
            Layout.preferredWidth: 70
            Layout.minimumWidth: 63
            spacing: 1
            Label {
                text: "VOLUME"
                color: root.theme.textMuted
                font.pixelSize: 8
                font.bold: true
                Layout.alignment: Qt.AlignHCenter
            }
            StudioFader {
                id: trackFader
                Layout.alignment: Qt.AlignHCenter
                Layout.preferredWidth: 65
                Layout.preferredHeight: 88
                Layout.maximumHeight: 88
                compact: true
                showDbScale: true
                theme: root.theme
                caption: root.trackData.name
                value: root.trackData.volume * 127
                onMoved: {
                    root.selected()
                    root.studio.setTrackVolume(root.trackIndex, value / 127.0)
                }
                onExactValueEdited: value => root.studio.setTrackVolume(root.trackIndex, value / 127.0)
            }
            Label {
                text: Math.round(root.trackData.volume * 127)
                color: root.theme.textMain
                font.pixelSize: 10
                font.family: root.theme.technicalFont
                Layout.alignment: Qt.AlignHCenter
            }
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
