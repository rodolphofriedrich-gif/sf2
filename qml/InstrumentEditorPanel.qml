import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property var theme
    required property var appWindow
    property int selectedTrackIndex: -1
    property int selectedLayerIndex: -1
    property var selectedTrack: null
    property var selectedLayer: ({})
    property bool hasLayer: false
    property string activeModule: ""
    readonly property string moduleId: "Instrumento & Timbre"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    function openAddInstrument() {
        if (selectedTrackIndex < 0)
            return
        appWindow.currentPresetTrack = selectedTrackIndex
        appWindow.currentPresetLayerIndex = -1
        appWindow.currentPresetReplace = false
        appWindow.currentPresetSoundFont = studio.activeSoundFont
        appWindow.openPresetDialog()
    }

    function displayPan(value) {
        return value < 0.48 ? "L " + Math.round((0.5 - value) * 200) :
               (value > 0.52 ? "R " + Math.round((value - 0.5) * 200) : "Center (0)")
    }

    InspectorSection {
        id: section
        width: root.width
        theme: root.theme
        visible: root.activeModule === root.moduleId
        title: "INSTRUMENTO & TIMBRE"
        moduleId: root.moduleId
        activeModule: root.activeModule
        summary: root.hasLayer ? root.selectedLayer.preset : "Nenhum instrumento"

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 7

            Label {
                visible: !root.selectedTrack
                text: "Crie ou selecione uma faixa para editar seus instrumentos."
                color: root.theme.textMuted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                visible: root.selectedTrack !== null && root.hasLayer
                Layout.fillWidth: true
                Label {
                    text: root.selectedTrack ? root.selectedTrack.name : ""
                    color: root.theme.textMain
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Button {
                    text: "+ Instrumento"
                    font.pixelSize: 11
                    Layout.preferredHeight: 29
                    onClicked: root.openAddInstrument()
                    palette.buttonText: root.theme.textStrong
                    background: Rectangle {
                        color: root.theme.buttonBg
                        radius: 5
                        border.color: root.theme.buttonBorder
                    }
                }
                Button {
                    text: "↺ Resetar"
                    font.pixelSize: 10
                    Layout.preferredHeight: 29
                    enabled: root.hasLayer
                    onClicked: root.studio.resetLayerParameters(
                        root.selectedTrackIndex, root.selectedLayerIndex)
                    ToolTip.visible: hovered
                    ToolTip.text: "Restaurar mixagem, zona de teclado e parâmetros do instrumento selecionado"
                }
            }

            ComboBox {
                id: inspectorLayerSelector
                visible: root.selectedTrack !== null && root.selectedTrack.layers.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 32
                model: root.selectedTrack ? root.selectedTrack.layers.map(function(layer) {
                    return (layer.preset || "?") + "  ·  " + (layer.soundFont || "")
                }) : []
                Binding {
                    target: inspectorLayerSelector
                    property: "currentIndex"
                    value: Math.max(0, Math.min(root.selectedLayerIndex,
                        Math.max(0, (root.selectedTrack ? root.selectedTrack.layers.length : 1) - 1)))
                    when: !inspectorLayerSelector.popup.visible
                }
                font.pixelSize: 11
                onActivated: root.selectLayerRequested(currentIndex)
                palette.buttonText: root.theme.textMain
                background: Rectangle {
                    color: root.theme.surfaceDeep
                    radius: 5
                    border.color: inspectorLayerSelector.visualFocus ? root.theme.accent : root.theme.line
                }
            }

            Label {
                visible: root.hasLayer
                text: root.hasLayer
                      ? root.selectedLayer.soundFont + " · Banco " + root.selectedLayer.bank +
                        " · Programa " + root.selectedLayer.program : ""
                color: root.theme.textMuted
                font.pixelSize: 11
                elide: Text.ElideMiddle
                Layout.fillWidth: true
            }

            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Volume da camada"
                from: 0
                to: 100
                stepSize: 1
                decimals: 0
                suffix: "%"
                value: root.hasLayer ? root.selectedLayer.volume * 100 : 100
                onValueEdited: newValue => root.studio.setLayerVolume(
                    root.selectedTrackIndex, root.selectedLayerIndex, newValue / 100)
            }

            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Pan (L ← 0 → R)"
                from: -100
                to: 100
                stepSize: 1
                decimals: 0
                value: root.hasLayer ? root.selectedLayer.pan * 200 - 100 : 0
                onValueEdited: newValue => root.studio.setLayerPan(
                    root.selectedTrackIndex, root.selectedLayerIndex, (newValue + 100) / 200)
            }

            Label {
                visible: root.hasLayer
                text: "ZONA DE TECLADO"
                color: root.theme.sectionHeader
                font.pixelSize: 11
                font.bold: true
            }
            RowLayout {
                visible: root.hasLayer
                Layout.fillWidth: true
                Label { text: "Início"; color: root.theme.textMuted; font.pixelSize: 11 }
                SpinBox {
                    id: lowKey
                    Layout.fillWidth: true
                    from: 0
                    to: highKey.value
                    Binding {
                        target: lowKey
                        property: "value"
                        value: root.hasLayer ? root.selectedLayer.lowKey : 0
                        when: !lowKey.activeFocus
                    }
                    onValueModified: root.studio.setLayerKeyRange(
                        root.selectedTrackIndex, root.selectedLayerIndex, value, highKey.value)
                }
                Label { text: "Fim"; color: root.theme.textMuted; font.pixelSize: 11 }
                SpinBox {
                    id: highKey
                    Layout.fillWidth: true
                    from: lowKey.value
                    to: 127
                    Binding {
                        target: highKey
                        property: "value"
                        value: root.hasLayer ? root.selectedLayer.highKey : 127
                        when: !highKey.activeFocus
                    }
                    onValueModified: root.studio.setLayerKeyRange(
                        root.selectedTrackIndex, root.selectedLayerIndex, lowKey.value, value)
                }
            }

            Label {
                visible: root.hasLayer
                text: "AFINAÇÃO DA CAMADA"
                color: root.theme.sectionHeader
                font.pixelSize: 11
                font.bold: true
            }
            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Transpose"
                from: -24
                to: 24
                stepSize: 1
                decimals: 0
                suffix: " st"
                value: root.hasLayer ? root.selectedLayer.transposeSemitones : 0
                onValueEdited: newValue => root.studio.setLayerSynthesisParameter(
                    root.selectedTrackIndex, root.selectedLayerIndex, "transposeSemitones", newValue)
            }
            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Fine tune"
                from: -100
                to: 100
                stepSize: 1
                decimals: 0
                suffix: " ct"
                value: root.hasLayer ? root.selectedLayer.fineTuneCents : 0
                onValueEdited: newValue => root.studio.setLayerSynthesisParameter(
                    root.selectedTrackIndex, root.selectedLayerIndex, "fineTuneCents", newValue)
            }

            Label {
                visible: root.hasLayer
                text: "OFFSET DE ENVIO DA CAMADA"
                color: root.theme.sectionHeader
                font.pixelSize: 11
                font.bold: true
            }
            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Offset de envio REV"
                from: 0
                to: 127
                stepSize: 1
                decimals: 0
                value: root.hasLayer ? root.selectedLayer.reverbSend : 64
                onValueEdited: newValue => root.studio.setLayerReverbSend(
                    root.selectedTrackIndex, root.selectedLayerIndex, Math.round(newValue))
            }
            EditableValueSlider {
                visible: root.hasLayer
                theme: root.theme
                caption: "Offset de envio CHO"
                from: 0
                to: 127
                stepSize: 1
                decimals: 0
                value: root.hasLayer ? root.selectedLayer.chorusSend : 0
                onValueEdited: newValue => root.studio.setLayerChorusSend(
                    root.selectedTrackIndex, root.selectedLayerIndex, Math.round(newValue))
            }
            Label {
                visible: root.hasLayer
                text: "REV efetivo = faixa + (offset − 64) · CHO efetivo = faixa + offset"
                color: root.theme.textMuted
                font.pixelSize: 11
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }

            RowLayout {
                visible: root.hasLayer
                Layout.fillWidth: true
                spacing: 5
                Button {
                    text: root.hasLayer && root.selectedLayer.muted ? "Desmutar" : "Mute"
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    onClicked: root.studio.setLayerMute(
                        root.selectedTrackIndex, root.selectedLayerIndex, !root.selectedLayer.muted)
                }
                Button {
                    text: root.hasLayer && root.selectedLayer.solo ? "Solo ativo" : "Solo"
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    onClicked: root.studio.setLayerSolo(
                        root.selectedTrackIndex, root.selectedLayerIndex, !root.selectedLayer.solo)
                }
                Button {
                    text: "Testar"
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    onClicked: root.studio.testLayer(root.selectedTrackIndex, root.selectedLayerIndex)
                }
            }
            RowLayout {
                visible: root.hasLayer
                Layout.fillWidth: true
                Button {
                    text: "Trocar preset"
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    onClicked: root.appWindow.openReplacePresetDialog(
                        root.selectedTrackIndex, root.selectedLayerIndex, root.selectedLayer.soundFont)
                }
                Button {
                    text: "Remover camada"
                    Layout.fillWidth: true
                    font.pixelSize: 11
                    onClicked: root.studio.removeLayer(root.selectedTrackIndex, root.selectedLayerIndex)
                    palette.buttonText: root.theme.dangerText
                }
            }

            Frame {
                visible: root.selectedTrack !== null && !root.hasLayer
                Layout.fillWidth: true
                padding: 12
                background: Rectangle {
                    color: root.theme.surfaceDeep
                    radius: 7
                    border.color: root.theme.lineStrong
                    border.width: 1
                }
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8
                    Label {
                        text: "Nenhum instrumento carregado nesta faixa."
                        color: root.theme.textMain
                        font.pixelSize: 12
                        font.bold: true
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                    Label {
                        text: "Adicione um instrumento para editar o timbre, envelope, filtro e modulação."
                        color: root.theme.textMuted
                        font.pixelSize: 11
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                    Button {
                        text: "Adicionar instrumento nesta faixa"
                        Layout.fillWidth: true
                        Layout.preferredHeight: 34
                        font.pixelSize: 11
                        onClicked: root.openAddInstrument()
                        palette.buttonText: root.theme.textStrong
                        background: Rectangle {
                            color: root.theme.buttonBg
                            radius: 5
                            border.color: root.theme.buttonBorder
                        }
                    }
                }
            }
        }
    }
}
