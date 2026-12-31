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
    property int pendingRemovalLayerIndex: -1
    property bool skipPanBlurCommit: false
    property bool skipVolumeBlurCommit: false

    onTrackDataChanged: {
        if (!panValueField.activeFocus)
            panValueField.text = Math.round(root.trackData.pan * 100).toString()
        if (!volumeValueField.activeFocus)
            volumeValueField.text = Math.round(root.trackData.volume * 127).toString()
    }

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

    // As camadas permanecem no QVariantList do controlador C++.
    // Não as copiamos para o ListModel das faixas, que não suporta listas
    // aninhadas como roles. A leitura direta mantém a atualização reativa
    // pelo sinal tracksChanged do StudioController.
    readonly property var layerList: {
        var tracks = root.studio.tracks;
        if (!tracks || root.trackIndex < 0 || root.trackIndex >= tracks.length)
            return [];
        var layers = tracks[root.trackIndex].layers;
        return layers || [];
    }

    readonly property var activeLayer: root.layerList.length > 0
        ? root.layerList[Math.max(0, Math.min(root.activeLayerIndex,
                                              root.layerList.length - 1))]
        : ({})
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
        border.color: root.isSelected ? root.theme.lineStrong : root.theme.line
        border.width: 1
    }

    // O handler do cartão mantém apenas o grab passivo de toque; Dial e Slider
    // conservam o grab exclusivo durante o arraste.
    TapHandler {
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.WithinBounds
        onTapped: root.selected()
    }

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
                        visible: root.layerList.length > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        // layerList é um array JS → .map() funciona normalmente
                        model: root.layerList.map(function(layer) { return layer.preset })
                        currentIndex: Math.max(0, Math.min(root.activeLayerIndex,
                            Math.max(0, root.layerList.length - 1)))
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
                        ToolTip.visible: hovered && root.layerList.length > 0
                        ToolTip.text: root.layerList.length > 0
                                      ? String(root.activeLayer.preset || "") + " · " +
                                        String(root.activeLayer.soundFont || "") : ""
                    }

                    Button {
                        visible: root.layerList.length === 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        text: "+ Adicionar instrumento"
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
                            border.width: 1
                        }
                    }

                    Button {
                        visible: root.layerList.length > 0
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
                        id: layerActionsButton
                        visible: root.layerList.length > 0
                        text: "⋯"
                        Layout.preferredWidth: 27
                        Layout.preferredHeight: 29
                        padding: 0
                        font.pixelSize: 16
                        onClicked: layerActionsMenu.popup()
                        ToolTip.visible: hovered
                        ToolTip.text: "Ações do instrumento selecionado"

                        Menu {
                            id: layerActionsMenu
                            MenuItem {
                                text: "Trocar preset"
                                onTriggered: {
                                    root.selected()
                                    root.replaceInstrument(root.trackIndex,
                                        Math.max(0, Math.min(root.activeLayerIndex,
                                            root.layerList.length - 1)),
                                        root.activeLayer.soundFont)
                                }
                            }
                            MenuItem {
                                text: "Remover instrumento desta faixa"
                                onTriggered: {
                                    root.selected()
                                    root.pendingRemovalLayerIndex = Math.max(0,
                                        Math.min(root.activeLayerIndex, root.layerList.length - 1))
                                    removeLayerDialog.open()
                                }
                            }
                        }
                    }
                }

                Label {
                    visible: root.layerList.length > 0
                    text: root.layerList.length > 0
                          ? String(root.activeLayer.soundFont || "") : ""
                    color: root.theme.textMuted
                    font.pixelSize: 10
                    elide: Text.ElideMiddle
                    Layout.fillWidth: true
                    ToolTip.visible: fontHover.hovered
                    ToolTip.text: root.layerList.length > 0
                                  ? String(root.activeLayer.soundFont || "") : ""
                    HoverHandler { id: fontHover }
                }
                Label {
                    visible: root.layerList.length === 0
                    text: "SEM INSTRUMENTO"
                    color: root.theme.textMuted
                    font.pixelSize: 10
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
                TextField {
                    id: panValueField
                    Layout.preferredWidth: 54
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignHCenter
                    text: Math.round(root.trackData.pan * 100).toString()
                    selectByMouse: true
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 10
                    font.family: root.theme.technicalFont
                    color: root.theme.textMain
                    background: Rectangle {
                        radius: 4
                        color: panValueField.activeFocus ? root.theme.surfaceSelected : root.theme.surfaceDeep
                        border.color: panValueField.activeFocus ? root.theme.accent : root.theme.line
                    }
                    function commit() {
                        const raw = text.trim()
                        const n = Number(raw)
                        if (raw.length === 0 || !Number.isFinite(n)) {
                            text = Math.round(root.trackData.pan * 100).toString()
                            return
                        }
                        const bounded = Math.max(0, Math.min(100, Math.round(n)))
                        text = bounded.toString()
                        root.selected()
                        root.studio.setTrackPan(root.trackIndex, bounded / 100.0)
                    }
                    onAccepted: {
                        skipPanBlurCommit = true
                        commit()
                        focus = false
                    }
                    onActiveFocusChanged: {
                        if (activeFocus) selectAll()
                        else if (skipPanBlurCommit) skipPanBlurCommit = false
                        else commit()
                    }
                    Keys.onEscapePressed: event => {
                        text = Math.round(root.trackData.pan * 100).toString()
                        focus = false
                        event.accepted = true
                    }
                    ToolTip.visible: panHover.hovered
                    ToolTip.text: "PAN: 0 = L100 · 50 = Centro · 100 = R100"
                    HoverHandler { id: panHover }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 118
                spacing: 3
                Label {
                    text: "ENVIOS"
                    color: root.theme.textMuted
                    font.pixelSize: 10
                    font.bold: true
                    font.letterSpacing: 1
                }
                EditableValueSlider {
                    theme: root.theme
                    compact: true
                    caption: "REV"
                    from: 0
                    to: 127
                    stepSize: 1
                    decimals: 0
                    value: root.trackData.reverbSend
                    onValueEdited: newValue => {
                        root.selected()
                        root.studio.setTrackReverbSend(root.trackIndex, Math.round(newValue))
                    }
                }
                EditableValueSlider {
                    theme: root.theme
                    compact: true
                    caption: "CHO"
                    from: 0
                    to: 127
                    stepSize: 1
                    decimals: 0
                    value: root.trackData.chorusSend
                    onValueEdited: newValue => {
                        root.selected()
                        root.studio.setTrackChorusSend(root.trackIndex, Math.round(newValue))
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
                        Layout.preferredHeight: 28
                        padding: 0
                        font.pixelSize: 11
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
                        Layout.preferredHeight: 28
                        padding: 0
                        font.pixelSize: 11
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
                    Layout.preferredHeight: 29
                    padding: 0
                    font.pixelSize: 10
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
                    font.pixelSize: 10
                    font.bold: true
                    Layout.alignment: Qt.AlignHCenter
                }
                StudioFader {
                    id: trackFader
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 76
                    Layout.minimumWidth: 76
                    Layout.preferredHeight: 77
                    Layout.maximumHeight: 77
                    compact: true
                    showDbScale: true
                    theme: root.theme
                    caption: root.trackData.name
                    defaultValue: 102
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
                TextField {
                    id: volumeValueField
                    Layout.preferredWidth: 54
                    Layout.preferredHeight: 22
                    Layout.alignment: Qt.AlignHCenter
                    text: Math.round(root.trackData.volume * 127).toString()
                    selectByMouse: true
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 11
                    font.bold: true
                    font.family: root.theme.technicalFont
                    color: root.theme.textMain
                    background: Rectangle {
                        radius: 4
                        color: volumeValueField.activeFocus ? root.theme.surfaceSelected : root.theme.surfaceDeep
                        border.color: volumeValueField.activeFocus ? root.theme.accent : root.theme.line
                    }
                    function commit() {
                        const raw = text.trim()
                        const n = Number(raw)
                        if (raw.length === 0 || !Number.isFinite(n)) {
                            text = Math.round(root.trackData.volume * 127).toString()
                            return
                        }
                        const bounded = Math.max(0, Math.min(127, Math.round(n)))
                        text = bounded.toString()
                        root.selected()
                        root.studio.setTrackVolume(root.trackIndex, bounded / 127.0)
                    }
                    onAccepted: {
                        skipVolumeBlurCommit = true
                        commit()
                        focus = false
                    }
                    onActiveFocusChanged: {
                        if (activeFocus) selectAll()
                        else if (skipVolumeBlurCommit) skipVolumeBlurCommit = false
                        else commit()
                    }
                    Keys.onEscapePressed: event => {
                        text = Math.round(root.trackData.volume * 127).toString()
                        focus = false
                        event.accepted = true
                    }
                    ToolTip.visible: volumeHover.hovered
                    ToolTip.text: "Volume MIDI: 0–127"
                    HoverHandler { id: volumeHover }
                }
            }
        }
    }

    Dialog {
        id: removeLayerDialog
        modal: true
        title: "Remover instrumento"
        standardButtons: Dialog.Ok | Dialog.Cancel
        width: 360
        anchors.centerIn: Overlay.overlay
        onAccepted: {
            const layerIndex = root.pendingRemovalLayerIndex
            root.pendingRemovalLayerIndex = -1
            if (layerIndex >= 0 && layerIndex < root.layerList.length)
                root.studio.removeLayer(root.trackIndex, layerIndex)
        }
        onRejected: root.pendingRemovalLayerIndex = -1
        contentItem: Label {
            color: root.theme.textMain
            wrapMode: Text.WordWrap
            text: root.pendingRemovalLayerIndex >= 0 &&
                  root.pendingRemovalLayerIndex < root.layerList.length
                  ? "Remover \"" +
                    String(root.layerList[root.pendingRemovalLayerIndex].preset || "este instrumento") +
                    "\" da faixa " + root.trackData.name + "?"
                  : "Deseja remover o instrumento selecionado desta faixa?"
        }
    }
}
