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
    readonly property string moduleId: "Filtro · Low-Pass SF2"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    function repaintFilterGraphs() {
        Qt.callLater(function() {
            filterGraph.requestPaint()
            filterEnvelopeGraph.requestPaint()
        })
    }
    onSelectedTrackIndexChanged: repaintFilterGraphs()
    onSelectedLayerIndexChanged: repaintFilterGraphs()
    Connections {
        target: root.studio
        function onTracksChanged() { root.repaintFilterGraphs() }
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
                        visible: root.activeModule === "Filtro · Low-Pass / Modulação"
                        title: "FILTRO · LOW-PASS SF2"
                        moduleId: "Filtro · Low-Pass / Modulação"
                        activeModule: root.activeModule
                        summary: root.hasLayer ? Math.round(root.selectedLayer.filterCutoffHz) + " Hz" : "Selecione uma camada"
    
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
                                    id: filterLayerSelector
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
                                        border.color: filterLayerSelector.visualFocus ? root.theme.accent : root.theme.line
                                    }
                                }
                            }
    
                            Label {
                                visible: !root.hasLayer
                                text: root.selectedTrack
                                      ? "Nenhum instrumento carregado nesta faixa. Adicione uma camada para editar o filtro."
                                      : "Selecione ou crie uma faixa para editar o filtro."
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
                                text: "Curva low-pass modelada em tempo real com Cutoff e Ressonância atuais. É uma representação aproximada, não uma medição direta da resposta interna do FluidSynth."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
    
                            Canvas {
                                id: filterGraph
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: 88
                                onPaint: {
                                    if (!root.hasLayer || width <= 0 || height <= 0)
                                        return
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
    
                                    const cutoff = Math.max(20, Math.min(20000,
                                        root.selectedLayer.filterCutoffHz))
                                    const resonance = Math.max(0, Math.min(960,
                                        root.selectedLayer.filterResonanceCb))
                                    const q = 0.707 + (resonance / 960) * 7.5
                                    const x0 = 7
                                    const x1 = width - 7
                                    const top = 7
                                    const bottom = height - 17
    
                                    ctx.strokeStyle = root.theme.lineSoft
                                    ctx.lineWidth = 1
                                    for (let row = 0; row < 4; ++row) {
                                        const y = top + row * (bottom - top) / 3
                                        ctx.beginPath()
                                        ctx.moveTo(x0, y)
                                        ctx.lineTo(x1, y)
                                        ctx.stroke()
                                    }
                                    for (let column = 0; column <= 4; ++column) {
                                        const x = x0 + column * (x1 - x0) / 4
                                        ctx.beginPath()
                                        ctx.moveTo(x, top)
                                        ctx.lineTo(x, bottom)
                                        ctx.stroke()
                                    }
    
                                    const points = []
                                    for (let i = 0; i <= 100; ++i) {
                                        const t = i / 100
                                        const frequency = 20 * Math.pow(1000, t)
                                        const ratio = frequency / cutoff
                                        const denominator = Math.sqrt(
                                            Math.pow(1 - ratio * ratio, 2) +
                                            Math.pow(ratio / q, 2))
                                        const magnitude = 1 / Math.max(0.0001, denominator)
                                        const db = Math.max(-36, Math.min(6,
                                            20 * Math.log10(Math.max(0.0001, magnitude))))
                                        const y = top + ((6 - db) / 42) * (bottom - top)
                                        points.push({x: x0 + t * (x1 - x0), y: y})
                                    }
    
                                    ctx.beginPath()
                                    ctx.moveTo(points[0].x, bottom)
                                    for (const point of points)
                                        ctx.lineTo(point.x, point.y)
                                    ctx.lineTo(points[points.length - 1].x, bottom)
                                    ctx.closePath()
                                    ctx.fillStyle = "rgba(157,107,255,0.16)"
                                    ctx.fill()
    
                                    ctx.beginPath()
                                    for (let i = 0; i < points.length; ++i) {
                                        if (i === 0)
                                            ctx.moveTo(points[i].x, points[i].y)
                                        else
                                            ctx.lineTo(points[i].x, points[i].y)
                                    }
                                    ctx.strokeStyle = "#B99AFF"
                                    ctx.lineWidth = 2
                                    ctx.stroke()
    
                                    const cutoffX = x0 + (Math.log(cutoff / 20) / Math.log(1000)) *
                                                    (x1 - x0)
                                    ctx.strokeStyle = "#C4B5FD"
                                    ctx.lineWidth = 1
                                    ctx.beginPath()
                                    ctx.moveTo(cutoffX, top)
                                    ctx.lineTo(cutoffX, bottom)
                                    ctx.stroke()
    
                                    ctx.fillStyle = root.theme.textMuted
                                    ctx.font = "10px sans-serif"
                                    ctx.textAlign = "left"
                                    ctx.fillText("20 Hz", x0, height - 3)
                                    ctx.textAlign = "right"
                                    ctx.fillText("20 kHz", x1, height - 3)
                                }
                            }
    
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Cutoff"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 48 }
                                Slider {
                                    id: filterCutoff
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 100
                                    value: root.hasLayer
                                           ? (Math.log(root.selectedLayer.filterCutoffHz / 20) / Math.log(1000)) * 100
                                           : 100
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterCutoffHz",
                                        20 * Math.pow(1000, value / 100))
                                }
                                Label {
                                    text: root.hasLayer ? Math.round(root.selectedLayer.filterCutoffHz) + " Hz" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 55
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Ressonância"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 70 }
                                Slider {
                                    id: filterResonance
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 960
                                    stepSize: 10
                                    value: root.hasLayer ? root.selectedLayer.filterResonanceCb : 0
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterResonanceCb", value)
                                }
                                Label {
                                    text: root.hasLayer ? Math.round(root.selectedLayer.filterResonanceCb) + " cB" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Env amount"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 70 }
                                Slider {
                                    id: filterEnvAmount
                                    Layout.fillWidth: true
                                    from: -12000
                                    to: 12000
                                    stepSize: 100
                                    value: root.hasLayer ? root.selectedLayer.filterEnvAmountCents : 0
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterEnvAmountCents", value)
                                }
                                Label {
                                    text: root.hasLayer
                                          ? (root.selectedLayer.filterEnvAmountCents > 0 ? "+" : "") +
                                            Math.round(root.selectedLayer.filterEnvAmountCents)
                                          : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
    
                            Label {
                                visible: root.hasLayer
                                text: "ENVELOPE DO FILTRO · MODULATION ENV"
                                color: root.theme.sectionHeader
                                font.pixelSize: 11
                                font.bold: true
                            }
                            Canvas {
                                id: filterEnvelopeGraph
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Layout.preferredHeight: 68
                                onPaint: {
                                    if (!root.hasLayer || width <= 0 || height <= 0)
                                        return
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    const sustain = Math.max(0, Math.min(1,
                                        root.selectedLayer.filterSustainPercent / 100))
                                    const attack = Math.max(8, Math.min(width * 0.32,
                                        20 * root.selectedLayer.filterAttackScale))
                                    const decay = Math.max(8, Math.min(width * 0.32,
                                        20 * root.selectedLayer.filterDecayScale))
                                    const x0 = 6
                                    const baseline = height - 16
                                    const x1 = Math.min(width * 0.36, x0 + attack)
                                    const x2 = Math.min(width * 0.70, x1 + decay)
                                    const x3 = width - 28
                                    const yTop = 7
                                    const ySustain = baseline - sustain * (baseline - yTop)
    
                                    ctx.strokeStyle = root.theme.lineSoft
                                    ctx.lineWidth = 1
                                    for (let row = 0; row < 3; ++row) {
                                        const y = yTop + row * (baseline - yTop) / 2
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
                                    ctx.fillStyle = "rgba(157,107,255,0.16)"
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
                                Label { text: "Attack"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 58 }
                                Slider {
                                    id: filterAttack
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.filterAttackScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterAttackScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.filterAttackScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Decay"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 58 }
                                Slider {
                                    id: filterDecay
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.filterDecayScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterDecayScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.filterDecayScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Sustain"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 58 }
                                Slider {
                                    id: filterSustain
                                    Layout.fillWidth: true
                                    from: 0
                                    to: 100
                                    stepSize: 1
                                    value: root.hasLayer ? root.selectedLayer.filterSustainPercent : 100
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterSustainPercent", value)
                                }
                                Label {
                                    text: root.hasLayer ? Math.round(root.selectedLayer.filterSustainPercent) + "%" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                            RowLayout {
                                visible: root.hasLayer
                                Layout.fillWidth: true
                                Label { text: "Release"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 58 }
                                Slider {
                                    id: filterRelease
                                    Layout.fillWidth: true
                                    from: 0.125
                                    to: 8
                                    stepSize: 0.125
                                    value: root.hasLayer ? root.selectedLayer.filterReleaseScale : 1
                                    onMoved: root.studio.setLayerSynthesisParameter(
                                        root.selectedTrackIndex, root.selectedLayerIndex, "filterReleaseScale", value)
                                }
                                Label {
                                    text: root.hasLayer ? root.selectedLayer.filterReleaseScale.toFixed(2) + "×" : ""
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                    Layout.preferredWidth: 42
                                }
                            }
                        }
                    }
}
