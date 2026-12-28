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
    readonly property string moduleId: "Envelope · Amp ADSR"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    function repaintEnvelope() {
        Qt.callLater(function() { ampEnvelopeGraph.requestPaint() })
    }
    onSelectedTrackIndexChanged: repaintEnvelope()
    onSelectedLayerIndexChanged: repaintEnvelope()
    Connections {
        target: root.studio
        function onTracksChanged() { root.repaintEnvelope() }
    }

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
                        visible: root.activeModule === "Envelope · Amp ADSR"
                        title: "ENVELOPE · AMP ADSR"
                        moduleId: "Envelope · Amp ADSR"
                        activeModule: root.activeModule
                        summary: root.hasLayer ? "Envelope do SoundFont" : "Selecione uma camada"
    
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
                                    id: envelopeLayerSelector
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
                                        border.color: envelopeLayerSelector.visualFocus ? root.theme.accent : root.theme.line
                                    }
                                }
                            }
    
                            Label {
                                visible: !root.hasLayer
                                text: root.selectedTrack
                                      ? "Nenhum instrumento carregado nesta faixa. Adicione uma camada para editar o envelope."
                                      : "Selecione ou crie uma faixa para editar o envelope."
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
                            Label {
                                visible: root.hasLayer
                                text: "Os multiplicadores preservam o envelope original do SF2 quando ficam em 1,0×."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
    
                            Canvas {
                                id: ampEnvelopeGraph
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: 82
                                onPaint: {
                                    if (!root.hasLayer || width <= 0 || height <= 0)
                                        return
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
    
                                    const x0 = 6
                                    const baseline = height - 17
                                    const yTop = 8
                                    const attack = Math.max(12, Math.min(width * 0.28,
                                        22 * root.selectedLayer.ampAttackScale))
                                    const decay = Math.max(12, Math.min(width * 0.28,
                                        22 * root.selectedLayer.ampDecayScale))
                                    const sustain = Math.pow(10, -root.selectedLayer.ampSustainDb / 20)
                                    const x1 = Math.min(width * 0.34, x0 + attack)
                                    const x2 = Math.min(width * 0.66, x1 + decay)
                                    const x3 = width - 34
                                    const ySustain = baseline - sustain * (baseline - yTop)
    
                                    ctx.strokeStyle = root.theme.lineSoft
                                    ctx.lineWidth = 1
                                    for (let row = 0; row < 4; ++row) {
                                        const y = yTop + row * (baseline - yTop) / 3
                                        ctx.beginPath()
                                        ctx.moveTo(x0, y)
                                        ctx.lineTo(width - 6, y)
                                        ctx.stroke()
                                    }
                                    for (const x of [x0, x1, x2, x3, width - 6]) {
                                        ctx.beginPath()
                                        ctx.moveTo(x, yTop)
                                        ctx.lineTo(x, baseline)
                                        ctx.stroke()
                                    }
    
                                    ctx.beginPath()
                                    ctx.moveTo(x0, baseline)
                                    ctx.lineTo(x1, yTop)
                                    ctx.lineTo(x2, ySustain)
                                    ctx.lineTo(x3, ySustain)
                                    ctx.lineTo(width - 6, baseline)
                                    ctx.closePath()
                                    ctx.fillStyle = "rgba(157,107,255,0.20)"
                                    ctx.fill()
    
                                    ctx.beginPath()
                                    ctx.moveTo(x0, baseline)
                                    ctx.lineTo(x1, yTop)
                                    ctx.lineTo(x2, ySustain)
                                    ctx.lineTo(x3, ySustain)
                                    ctx.lineTo(width - 6, baseline)
                                    ctx.strokeStyle = "#B99AFF"
                                    ctx.lineWidth = 2
                                    ctx.stroke()
    
                                    ctx.fillStyle = root.theme.textMuted
                                    ctx.font = "10px sans-serif"
                                    ctx.textAlign = "center"
                                    ctx.fillText("A", (x0 + x1) / 2, height - 3)
                                    ctx.fillText("D", (x1 + x2) / 2, height - 3)
                                    ctx.fillText("S", (x2 + x3) / 2, height - 3)
                                    ctx.fillText("R", (x3 + width - 6) / 2, height - 3)
                                }
                            }
    
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Attack"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: ampAttack
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.ampAttackScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "ampAttackScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.ampAttackScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Decay"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: ampDecay
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.ampDecayScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "ampDecayScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.ampDecayScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Sustain"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: ampSustain
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 48
                                    stepSize: 1
                                    value: root.hasLayer ? root.selectedLayer.ampSustainDb : 0
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "ampSustainDb", value)
                                }
                                Label {
                                    text: root.hasLayer ? "−" + Math.round(root.selectedLayer.ampSustainDb) + " dB" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Release"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: ampRelease
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.ampReleaseScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "ampReleaseScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.ampReleaseScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                        }
                    }
}
