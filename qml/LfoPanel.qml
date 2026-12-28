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
    readonly property string moduleId: "LFO · Vibrato"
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

    InspectorSection {
                id: section
                        width: root.width
                        theme: root.theme
                        visible: root.activeModule === "LFO · Vibrato"
                        title: "LFO · VIBRATO"
                        moduleId: "LFO · Vibrato"
                        activeModule: root.activeModule
                        summary: root.hasLayer ? "Pitch modulation SF2" : "Sem instrumento"
    
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 7
                            RowLayout {
                                visible: root.selectedTrack !== null && root.selectedTrack.layers.length > 1
                                Layout.fillWidth: true
                                Label {
                                    text: "Camada"
                                    color: root.theme.textMuted
                                    font.pixelSize: 11
                                }
                                ComboBox {
                                    id: lfoLayerSelector
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 32
                                    model: root.selectedTrack ? root.selectedTrack.layers.map(function(layer) {
                                        return layer.preset
                                    }) : []
                                    currentIndex: Math.max(0, Math.min(root.selectedLayerIndex,
                                        Math.max(0, root.selectedTrack.layers.length - 1)))
                                    font.pixelSize: 11
                                    onActivated: root.selectLayerRequested(currentIndex)
                                    palette.buttonText: root.theme.textMain
                                    background: Rectangle {
                                        color: root.theme.surfaceDeep
                                        radius: 5
                                        border.color: lfoLayerSelector.visualFocus ? root.theme.accent : root.theme.line
                                    }
                                }
                            }
                            Label {
                                visible: !root.hasLayer
                                text: root.selectedTrack
                                      ? "Nenhum instrumento carregado nesta faixa. Adicione uma camada para editar o vibrato."
                                      : "Selecione ou crie uma faixa para editar o vibrato."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                            Button {
                                visible: !root.hasLayer && root.selectedTrack !== null
                                text: "Adicionar instrumento nesta faixa"
                                Layout.fillWidth: true
                                Layout.preferredHeight: 34
                                font.pixelSize: 11
                                onClicked: root.openAddInstrument()
                            }
                            Canvas {
                                id: lfoWaveform
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: 48
                                onPaint: {
                                    if (!root.hasLayer || width <= 0)
                                        return
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    ctx.strokeStyle = root.theme.lineSoft
                                    ctx.lineWidth = 1
                                    ctx.beginPath()
                                    ctx.moveTo(4, height / 2)
                                    ctx.lineTo(width - 4, height / 2)
                                    ctx.stroke()
                                    ctx.beginPath()
                                    for (let x = 0; x <= width - 8; x += 1) {
                                        const phase = x / Math.max(1, width - 8) * Math.PI * 4
                                        const y = height / 2 - Math.sin(phase) *
                                                  Math.min(15, height * 0.34)
                                        if (x === 0)
                                            ctx.moveTo(4 + x, y)
                                        else
                                            ctx.lineTo(4 + x, y)
                                    }
                                    ctx.strokeStyle = "#B99AFF"
                                    ctx.lineWidth = 2
                                    ctx.stroke()
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label {
                                    text: "Forma de onda"
                                    color: root.theme.textMuted
                                    font.pixelSize: 11
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: "Senoidal"
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                }
                                Label {
                                    text: "Destino: Pitch"
                                    color: root.theme.accentLight
                                    font.pixelSize: 11
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Rate"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: vibratoRate
                                    Layout.fillWidth: true
                                    from: 0.1
                                    to: 10
                                    stepSize: 0.1
                                    value: root.hasLayer ? root.selectedLayer.vibratoRateScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "vibratoRateScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.vibratoRateScale.toFixed(1) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    Layout.preferredWidth: 38
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Depth"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: vibratoDepth
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 1200
                                    stepSize: 10
                                    value: root.hasLayer ? root.selectedLayer.vibratoDepthCents : 0
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "vibratoDepthCents", value)
                                }
                                Label {
                                    text: root.hasLayer ? Math.round(root.selectedLayer.vibratoDepthCents) + " ct" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    Layout.preferredWidth: 38
                                }
                            }
                            Label {
                                visible: root.hasLayer
                                text: "O LFO vibrato utiliza a onda senoidal nativa do gerador de vibrato SF2."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }
                    }
}
