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
        "#9D6BFF", "#22D3EE", "#F472B6", "#34D399",
        "#FBBF24", "#60A5FA"
    ]
    readonly property color trackColor: trackColors[root.trackIndex % trackColors.length]
    readonly property string latestEventSignature: studio.recentMidiEvents.length > 0
        ? String(studio.recentMidiEvents[0].time) + "|" + String(studio.recentMidiEvents[0].text) : ""
    readonly property bool latestEventMatchesTrack: studio.recentMidiEvents.length > 0 &&
        (trackData.midiChannel === -1 ||
         Number(studio.recentMidiEvents[0].channel) === trackData.midiChannel + 1)
    readonly property var activeLayer: root.trackData.layers.length > 0
        ? root.trackData.layers[Math.max(0, Math.min(root.activeLayerIndex,
                                      root.trackData.layers.length - 1))] : ({})
    property bool midiActivityPulse: false

    onLatestEventSignatureChanged: {
        if (latestEventMatchesTrack) {
            midiActivityPulse = true
            activityTimer.restart()
        }
    }

    Timer {
        id: activityTimer
        interval: 190
        repeat: false
        onTriggered: root.midiActivityPulse = false
    }

    padding: 7
    background: Rectangle {
        color: root.isSelected ? root.theme.surfaceSelected : root.theme.surface
        radius: 8
        border.color: root.isSelected ? root.theme.accent : root.theme.line
        border.width: root.isSelected ? 1.5 : 1
    }

    // A faixa não captura eventos globais: cada controle recebe diretamente
    // o ponteiro. A seleção ocorre pelos controles e pela identificação.
    Rectangle {
        width: 4
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.margins: 3
        radius: 2
        color: root.isSelected ? root.theme.accent : root.trackColor
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 8
        spacing: 4

        // Linha 1: identificação, MIDI e instrumento
        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 47
            spacing: 6

            ColumnLayout {
                Layout.preferredWidth: 91
                Layout.minimumWidth: 78
                spacing: 1

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Label {
                        text: ("0" + (root.trackIndex + 1)).slice(-2)
                        color: root.trackColor
                        font.pixelSize: 19
                        font.bold: true
                        font.family: root.theme.technicalFont
                    }
                    Rectangle {
                        width: 7
                        height: 7
                        radius: 4
                        color: root.midiActivityPulse ? root.theme.success : root.theme.line
                        Behavior on color { ColorAnimation { duration: 100 } }
                        ToolTip.visible: ledHover.hovered
                        ToolTip.text: "Atividade MIDI recente nesta faixa"
                        HoverHandler { id: ledHover }
                    }
                }

                TextField {
                    id: nameEditor
                    visible: root.editingName
                    Layout.fillWidth: true
                    Layout.preferredHeight: 25
                    maximumLength: 32
                    font.pixelSize: 11
                    text: root.trackData.name
                    selectByMouse: true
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
                    id: trackNameLabel
                    visible: !root.editingName
                    text: root.trackData.name
                    color: root.theme.textMain
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    HoverHandler { id: nameHover }
                    ToolTip.visible: nameHover.hovered
                    ToolTip.text: root.trackData.name + " · duplo clique para renomear"
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: root.selected()
                        onDoubleClicked: {
                            root.selected()
                            root.editingName = true
                            nameEditor.text = root.trackData.name
                            nameEditor.forceActiveFocus()
                            nameEditor.selectAll()
                        }
                    }
                }
            }

            ComboBox {
                id: midiInput
                Layout.preferredWidth: 92
                Layout.minimumWidth: 82
                Layout.preferredHeight: 30
                font.pixelSize: 11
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
                    border.width: midiInput.visualFocus ? 2 : 1
                }
                ToolTip.visible: hovered
                ToolTip.text: "Canal MIDI recebido por esta faixa"
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 130
                spacing: 2

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    ComboBox {
                        id: layerSelector
                        visible: root.trackData.layers.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        model: root.trackData.layers.map(function(layer) { return layer.preset })
                        currentIndex: Math.max(0, Math.min(root.activeLayerIndex,
                            Math.max(0, root.trackData.layers.length - 1)))
                        font.pixelSize: 11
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
                        ToolTip.visible: hovered && root.trackData.layers.length > 0
                        ToolTip.text: root.trackData.layers.length > 0
                                      ? String(root.activeLayer.preset || "") + " · " +
                                        String(root.activeLayer.soundFont || "") : ""
                    }

                    Button {
                        visible: root.trackData.layers.length === 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        text: "+ Adicionar instrumento"
                        font.pixelSize: 11
                        onClicked: {
                            root.selected()
                            root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                        }
                        palette.buttonText: root.theme.textMuted
                        background: Rectangle {
                            color: root.theme.surfaceDeep
                            radius: 5
                            border.color: root.theme.lineStrong
                            border.width: 1
                        }
                    }

                    Button {
                        visible: root.trackData.layers.length > 0
                        text: "+"
                        Layout.preferredWidth: 29
                        Layout.preferredHeight: 30
                        font.pixelSize: 16
                        onClicked: {
                            root.selected()
                            root.assignInstrument(root.trackIndex, root.studio.activeSoundFont)
                        }
                        palette.buttonText: root.theme.accentLight
                        background: Rectangle {
                            color: root.theme.surfaceRaised
                            radius: 5
                            border.color: root.theme.accentBorder
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: "Adicionar outra camada ao mesmo canal"
                    }

                    ToolButton {
                        visible: root.trackData.layers.length > 0
                        text: "✎"
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        padding: 0
                        onClicked: {
                            root.selected()
                            instrumentPopup.open()
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: "Editar camada selecionada"
                    }

                    ToolButton {
                        visible: root.trackData.layers.length > 0
                        text: "−"
                        Layout.preferredWidth: 32
                        Layout.preferredHeight: 32
                        padding: 0
                        font.pixelSize: 17
                        palette.buttonText: root.theme.dangerText
                        background: Rectangle {
                            color: root.theme.dangerBg
                            radius: 5
                            border.color: root.theme.dangerBorder
                        }
                        onClicked: {
                            root.selected()
                            removeLayerDialog.open()
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: "Remover a camada selecionada"
                    }
                }

                Label {
                    visible: root.trackData.layers.length > 0
                    text: root.trackData.layers.length > 0
                          ? String(root.activeLayer.soundFont || "") : ""
                    color: root.theme.textMuted
                    font.pixelSize: 11
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                    ToolTip.visible: fontHover.hovered
                    ToolTip.text: root.trackData.layers.length > 0
                                  ? String(root.activeLayer.soundFont || "") : ""
                    HoverHandler { id: fontHover }
                }
                Label {
                    visible: root.trackData.layers.length === 0
                    text: "SEM INSTRUMENTO"
                    color: root.theme.textMuted
                    font.pixelSize: 11
                    horizontalAlignment: Text.AlignHCenter
                    Layout.fillWidth: true
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 1
            color: root.theme.line
        }

        // Linha 2: pan, envios, M/S/PANIC e volume
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 6

            ColumnLayout {
                Layout.preferredWidth: 62
                Layout.minimumWidth: 62
                spacing: 0
                StudioKnob {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 60
                    Layout.preferredHeight: 69
                    caption: "PAN"
                    suffix: ""
                    resetValue: 50
                    theme: root.theme
                    from: 0
                    to: 100
                    sourceValue: root.trackData.pan * 100
                    onValueEdited: editedValue => {
                        root.selected()
                        root.studio.setTrackPan(root.trackIndex, editedValue / 100.0)
                    }
                    onResetRequested: {
                        root.selected()
                        root.studio.setTrackPan(root.trackIndex, 0.5)
                    }
                }
                Label {
                    text: root.trackData.pan < 0.48
                          ? "L" + Math.round((0.5 - root.trackData.pan) * 200)
                          : (root.trackData.pan > 0.52
                             ? "R" + Math.round((root.trackData.pan - 0.5) * 200) : "C (0)")
                    color: root.theme.textMain
                    font.pixelSize: 11
                    font.family: root.theme.technicalFont
                    Layout.alignment: Qt.AlignHCenter
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 118
                spacing: 3
                Label {
                    text: "ENVIOS"
                    color: root.theme.textMuted
                    font.pixelSize: 11
                    font.bold: true
                    font.letterSpacing: 1
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 25 }
                    Slider {
                        id: reverbSlider
                        Layout.fillWidth: true
                        implicitHeight: 30
                        from: 0
                        to: 127
                        stepSize: 1
                        value: reverbDrag.value
                        onMoved: {
                            root.selected()
                            root.studio.setTrackReverbSend(root.trackIndex, Math.round(value))
                        }
                        background: Rectangle {
                            x: reverbSlider.leftPadding
                            y: reverbSlider.topPadding + (reverbSlider.availableHeight - height) / 2
                            width: reverbSlider.availableWidth
                            height: 4
                            radius: 2
                            color: root.theme.surfaceDeep
                            Rectangle {
                                width: parent.width * reverbSlider.visualPosition
                                height: parent.height
                                radius: 2
                                color: root.theme.accent
                            }
                        }
                        handle: Rectangle {
                            x: reverbSlider.leftPadding + reverbSlider.visualPosition *
                               (reverbSlider.availableWidth - width)
                            y: reverbSlider.topPadding + (reverbSlider.availableHeight - height) / 2
                            width: 16
                            height: 16
                            radius: 7
                            color: root.theme.accentLight
                            border.color: root.theme.textStrong
                        }
                        StudioDragArea {
                            id: reverbDrag
                            anchors.fill: parent
                            z: 10
                            targetControl: reverbSlider
                            sourceValue: root.trackData.reverbSend
                            axis: "horizontal"
                            absolutePosition: true
                            minimumValue: 0
                            maximumValue: 127
                            resetValue: 40
                            onValueEdited: editedValue => {
                                root.selected()
                                root.studio.setTrackReverbSend(root.trackIndex, Math.round(editedValue))
                            }
                        }
                        ToolTip.visible: hovered && pressed
                        ToolTip.text: "Reverb da faixa: " + Math.round(value) +
                                      " · duplo clique restaura 40"
                    }
                    Label {
                        text: Math.round(root.trackData.reverbSend)
                        color: root.theme.textMain
                        font.pixelSize: 11
                        font.family: root.theme.technicalFont
                        Layout.preferredWidth: 26
                        horizontalAlignment: Text.AlignRight
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 25 }
                    Slider {
                        id: chorusSlider
                        Layout.fillWidth: true
                        implicitHeight: 24
                        from: 0
                        to: 127
                        stepSize: 1
                        value: chorusDrag.value
                        onMoved: {
                            root.selected()
                            root.studio.setTrackChorusSend(root.trackIndex, Math.round(value))
                        }
                        background: Rectangle {
                            x: chorusSlider.leftPadding
                            y: chorusSlider.topPadding + (chorusSlider.availableHeight - height) / 2
                            width: chorusSlider.availableWidth
                            height: 4
                            radius: 2
                            color: root.theme.surfaceDeep
                            Rectangle {
                                width: parent.width * chorusSlider.visualPosition
                                height: parent.height
                                radius: 2
                                color: root.theme.accent
                            }
                        }
                        handle: Rectangle {
                            x: chorusSlider.leftPadding + chorusSlider.visualPosition *
                               (chorusSlider.availableWidth - width)
                            y: chorusSlider.topPadding + (chorusSlider.availableHeight - height) / 2
                            width: 16
                            height: 16
                            radius: 7
                            color: root.theme.accentLight
                            border.color: root.theme.textStrong
                        }
                        StudioDragArea {
                            id: chorusDrag
                            anchors.fill: parent
                            z: 10
                            targetControl: chorusSlider
                            sourceValue: root.trackData.chorusSend
                            axis: "horizontal"
                            absolutePosition: true
                            minimumValue: 0
                            maximumValue: 127
                            resetValue: 0
                            onValueEdited: editedValue => {
                                root.selected()
                                root.studio.setTrackChorusSend(root.trackIndex, Math.round(editedValue))
                            }
                        }
                        ToolTip.visible: hovered && pressed
                        ToolTip.text: "Chorus da faixa: " + Math.round(value) +
                                      " · duplo clique restaura 0"
                    }
                    Label {
                        text: Math.round(root.trackData.chorusSend)
                        color: root.theme.textMain
                        font.pixelSize: 11
                        font.family: root.theme.technicalFont
                        Layout.preferredWidth: 26
                        horizontalAlignment: Text.AlignRight
                    }
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 100
                Layout.minimumWidth: 94
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    Button {
                        text: "M"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        padding: 0
                        font.pixelSize: 12
                        font.bold: true
                        onClicked: {
                            root.selected()
                            root.studio.setTrackMute(root.trackIndex, !root.trackData.muted)
                        }
                        palette.buttonText: root.trackData.muted ? root.theme.dangerText : root.theme.textMuted
                        background: Rectangle {
                            radius: 6
                            color: root.trackData.muted ? root.theme.dangerBg : root.theme.surfaceRaised
                            border.color: root.trackData.muted ? root.theme.danger : root.theme.line
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: root.trackData.muted ? "Desmutar faixa" : "Mutar faixa"
                    }
                    Button {
                        text: "S"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        padding: 0
                        font.pixelSize: 12
                        font.bold: true
                        onClicked: {
                            root.selected()
                            root.studio.setTrackSolo(root.trackIndex, !root.trackData.solo)
                        }
                        palette.buttonText: root.trackData.solo ? root.theme.accentLight : root.theme.textMuted
                        background: Rectangle {
                            radius: 6
                            color: root.trackData.solo ? root.theme.soloBg : root.theme.surfaceRaised
                            border.color: root.trackData.solo ? root.theme.accent : root.theme.line
                        }
                        ToolTip.visible: hovered
                        ToolTip.text: root.trackData.solo ? "Desativar solo" : "Solo exclusivo da faixa"
                    }
                }

                Button {
                    text: "PANIC"
                    Layout.fillWidth: true
                    Layout.preferredHeight: 32
                    padding: 0
                    font.pixelSize: 11
                    font.bold: true
                    onClicked: {
                        root.selected()
                        root.studio.panicTrack(root.trackIndex)
                    }
                    palette.buttonText: root.theme.dangerText
                    background: Rectangle {
                        color: root.theme.dangerBg
                        radius: 6
                        border.color: root.theme.dangerBorder
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Interromper as notas desta faixa"
                }
            }

            ColumnLayout {
                Layout.preferredWidth: 82
                Layout.minimumWidth: 78
                spacing: 0
                Label {
                    text: "VOLUME"
                    color: root.theme.textMuted
                    font.pixelSize: 11
                    font.bold: true
                    Layout.alignment: Qt.AlignHCenter
                }
                StudioFader {
                    id: trackFader
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 84
                    Layout.minimumWidth: 84
                    Layout.preferredHeight: 77
                    Layout.maximumHeight: 77
                    compact: true
                    showDbScale: true
                    defaultValue: 102
                    theme: root.theme
                    caption: root.trackData.name
                    sourceValue: root.trackData.volume * 127
                    onValueEdited: editedValue => {
                        root.selected()
                        root.studio.setTrackVolume(root.trackIndex, editedValue / 127.0)
                    }
                    onResetRequested: {
                        root.selected()
                        root.studio.setTrackVolume(root.trackIndex, 102 / 127.0)
                    }
                }
                Label {
                    text: Math.round(root.trackData.volume * 127)
                    color: root.theme.textMain
                    font.pixelSize: 12
                    font.bold: true
                    font.family: root.theme.technicalFont
                    Layout.alignment: Qt.AlignHCenter
                }
            }
        }
    }

    Dialog {
        id: removeLayerDialog
        title: "Remover instrumento"
        modal: true
        anchors.centerIn: Overlay.overlay
        standardButtons: Dialog.Yes | Dialog.No
        Label {
            width: 300
            wrapMode: Text.WordWrap
            text: "Remover \"" + String(root.activeLayer.preset || "esta camada") +
                  "\" da " + root.trackData.name + "? Esta ação não pode ser desfeita."
            color: root.theme.textMain
        }
        onAccepted: {
            const nextLayerIndex = Math.max(0, Math.min(
                root.activeLayerIndex, root.trackData.layers.length - 2))
            root.studio.removeLayer(root.trackIndex, root.activeLayerIndex)
            root.layerSelected(nextLayerIndex)
        }
    }

    InstrumentLayerPopup {
        id: instrumentPopup
        studio: root.studio
        theme: root.theme
        trackIndex: root.trackIndex
        trackName: root.trackData.name
        layerIndex: Math.max(0, Math.min(root.activeLayerIndex, root.trackData.layers.length - 1))
        trackData: root.trackData
        onRequestReplacePreset: (trackIndex, layerIndex, soundFont) =>
            root.replaceInstrument(trackIndex, layerIndex, soundFont)
    }
}
