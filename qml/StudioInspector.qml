import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme
    required property int selectedTrackIndex
    required property int selectedLayerIndex

    property string soundFontChoice: ""
    property string presetFilter: ""
    property string activeModule: "Instrumento & Timbre"
    signal moduleChangeRequested(string moduleId)

    readonly property var selectedTrack: selectedTrackIndex >= 0 &&
                                         selectedTrackIndex < studio.tracks.length
                                         ? studio.tracks[selectedTrackIndex] : null
    readonly property bool hasLayer: selectedTrack !== null &&
                                     selectedTrack.layers.length > 0 &&
                                     selectedLayerIndex >= 0 &&
                                     selectedLayerIndex < selectedTrack.layers.length
    readonly property var selectedLayer: hasLayer ? selectedTrack.layers[selectedLayerIndex] : ({})

    signal selectLayerRequested(int index)

    function repaintSelectedLayerGraphs() {
        Qt.callLater(function() {
            ampEnvelopeGraph.requestPaint()
            filterGraph.requestPaint()
            filterEnvelopeGraph.requestPaint()
        })
    }

    onSelectedTrackIndexChanged: {
        appWindow.currentPresetTrack = selectedTrackIndex
        if (soundFontChoice.length === 0)
            soundFontChoice = studio.activeSoundFont
        repaintSelectedLayerGraphs()
    }
    onSelectedLayerIndexChanged: repaintSelectedLayerGraphs()

    Connections {
        target: root.studio
        function onTracksChanged() {
            ampEnvelopeGraph.requestPaint()
            filterGraph.requestPaint()
            filterEnvelopeGraph.requestPaint()
        }
    }

    function displayPan(value) {
        return value < 0.48 ? "L " + Math.round((0.5 - value) * 200) :
               (value > 0.52 ? "R " + Math.round((value - 0.5) * 200) : "Center (0)")
    }

    function scrollToActiveModule() {
        for (let i = 0; i < sections.children.length; ++i) {
            const section = sections.children[i]
            if (section.moduleId === activeModule) {
                inspectorScroll.contentY = Math.max(0, section.y - 4)
                return
            }
        }
    }

    onActiveModuleChanged: Qt.callLater(scrollToActiveModule)
    Component.onCompleted: Qt.callLater(scrollToActiveModule)

    function openAddInstrument() {
        if (selectedTrackIndex < 0)
            return
        appWindow.currentPresetTrack = selectedTrackIndex
        appWindow.currentPresetLayerIndex = -1
        appWindow.currentPresetReplace = false
        appWindow.currentPresetSoundFont = studio.activeSoundFont
        appWindow.openPresetDialog()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 7

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                text: root.activeModule.toUpperCase()
                color: root.theme.textMain
                font.pixelSize: 14
                font.bold: true
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Label {
                text: root.selectedTrack
                      ? "FAIXA " + (root.selectedTrackIndex + 1) + " · " + root.selectedTrack.name
                      : "SEM FAIXA"
                color: root.theme.accent
                font.pixelSize: 11
                font.family: root.theme.technicalFont
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
        }

        Flickable {
            id: inspectorScroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: width
            contentHeight: sections.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ScrollBar {
                policy: ScrollBar.AsNeeded
                width: 8
                contentItem: Rectangle {
                    radius: 4
                    color: parent.pressed ? root.theme.accent : root.theme.lineSoft
                }
            }

            Column {
                id: sections
                width: inspectorScroll.width
                spacing: 7

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Instrumento & Timbre"
                    title: "INSTRUMENTO & TIMBRE"
                    moduleId: "Instrumento & Timbre"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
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
                        }

                        ComboBox {
                            id: inspectorLayerSelector
                            visible: root.selectedTrack !== null && root.selectedTrack.layers.length > 0
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            model: root.selectedTrack ? root.selectedTrack.layers.map(function(layer) {
                                return layer.preset
                            }) : []
                            currentIndex: Math.max(0, Math.min(root.selectedLayerIndex,
                                Math.max(0, (root.selectedTrack ? root.selectedTrack.layers.length : 1) - 1)))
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

                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Volume"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 55 }
                            Slider {
                                id: layerVolume
                                Layout.fillWidth: true
                                from: 0
                                to: 1
                                value: root.hasLayer ? root.selectedLayer.volume : 1
                                onMoved: root.studio.setLayerVolume(root.selectedTrackIndex, root.selectedLayerIndex, value)
                            }
                            Label {
                                text: root.hasLayer ? Math.round(root.selectedLayer.volume * 100) + "%" : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                Layout.preferredWidth: 35
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Pan"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 55 }
                            Slider {
                                id: layerPan
                                Layout.fillWidth: true
                                from: 0
                                to: 1
                                value: root.hasLayer ? root.selectedLayer.pan : 0.5
                                onMoved: root.studio.setLayerPan(root.selectedTrackIndex, root.selectedLayerIndex, value)
                            }
                            Label {
                                text: root.hasLayer ? root.displayPan(root.selectedLayer.pan) : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                Layout.preferredWidth: 67
                                horizontalAlignment: Text.AlignRight
                            }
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
                                value: root.hasLayer ? root.selectedLayer.lowKey : 0
                                onValueModified: root.studio.setLayerKeyRange(
                                    root.selectedTrackIndex, root.selectedLayerIndex, value, highKey.value)
                            }
                            Label { text: "Fim"; color: root.theme.textMuted; font.pixelSize: 11 }
                            SpinBox {
                                id: highKey
                                Layout.fillWidth: true
                                from: lowKey.value
                                to: 127
                                value: root.hasLayer ? root.selectedLayer.highKey : 127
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
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Transpose"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 55 }
                            Slider {
                                id: transposeSlider
                                Layout.fillWidth: true
                                from: -24
                                to: 24
                                stepSize: 1
                                value: root.hasLayer ? root.selectedLayer.transposeSemitones : 0
                                onMoved: root.studio.setLayerSynthesisParameter(
                                    root.selectedTrackIndex, root.selectedLayerIndex, "transposeSemitones", value)
                            }
                            Label {
                                text: root.hasLayer
                                      ? (root.selectedLayer.transposeSemitones > 0 ? "+" : "") +
                                        root.selectedLayer.transposeSemitones + " st"
                                      : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                font.family: root.theme.technicalFont
                                Layout.preferredWidth: 42
                                horizontalAlignment: Text.AlignRight
                            }
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Fine tune"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 55 }
                            Slider {
                                id: fineTuneSlider
                                Layout.fillWidth: true
                                from: -100
                                to: 100
                                stepSize: 1
                                value: root.hasLayer ? root.selectedLayer.fineTuneCents : 0
                                onMoved: root.studio.setLayerSynthesisParameter(
                                    root.selectedTrackIndex, root.selectedLayerIndex, "fineTuneCents", value)
                            }
                            Label {
                                text: root.hasLayer
                                      ? (root.selectedLayer.fineTuneCents > 0 ? "+" : "") +
                                        root.selectedLayer.fineTuneCents + " ct"
                                      : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                font.family: root.theme.technicalFont
                                Layout.preferredWidth: 42
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Label {
                            visible: root.hasLayer
                            text: "TRIM DE EFEITOS DA CAMADA"
                            color: root.theme.sectionHeader
                            font.pixelSize: 11
                            font.bold: true
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 30 }
                            Slider {
                                id: layerReverb
                                Layout.fillWidth: true
                                from: 0
                                to: 127
                                value: root.hasLayer ? root.selectedLayer.reverbSend : 64
                                onMoved: root.studio.setLayerReverbSend(
                                    root.selectedTrackIndex, root.selectedLayerIndex, Math.round(value))
                            }
                            Label {
                                text: root.hasLayer ? Math.round(root.selectedLayer.reverbSend) : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                Layout.preferredWidth: 26
                            }
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 11; Layout.preferredWidth: 30 }
                            Slider {
                                id: layerChorus
                                Layout.fillWidth: true
                                from: 0
                                to: 127
                                value: root.hasLayer ? root.selectedLayer.chorusSend : 0
                                onMoved: root.studio.setLayerChorusSend(
                                    root.selectedTrackIndex, root.selectedLayerIndex, Math.round(value))
                            }
                            Label {
                                text: root.hasLayer ? "+" + Math.round(root.selectedLayer.chorusSend) : ""
                                color: root.theme.textMain
                                font.pixelSize: 11
                                Layout.preferredWidth: 26
                            }
                        }
                        Label {
                            visible: root.hasLayer
                            text: "REV efetivo = faixa + (trim − 64) · CHO efetivo = faixa + trim"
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

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Envelope · Amp ADSR"
                    title: "ENVELOPE · AMP ADSR"
                    moduleId: "Envelope · Amp ADSR"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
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

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Filtro · Low-Pass / Modulação"
                    title: "FILTRO · LOW-PASS SF2"
                    moduleId: "Filtro · Low-Pass / Modulação"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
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

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "LFO · Vibrato"
                    title: "LFO · VIBRATO"
                    moduleId: "LFO · Vibrato"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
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

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Efeitos & Envios · FX Rack"
                    title: "EFEITOS & ENVIOS · FX RACK"
                    moduleId: "Efeitos & Envios · FX Rack"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: (studio.reverbEnabled ? "Reverb ON" : "Reverb BYPASS") +
                             " · " + (studio.chorusEnabled ? "Chorus ON" : "Chorus BYPASS")

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 9

                        Frame {
                            Layout.fillWidth: true
                            padding: 8
                            background: Rectangle {
                                color: root.theme.surfaceDeep
                                radius: 6
                                border.color: root.theme.line
                            }
                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label {
                                        text: "REVERB · FLUIDSYNTH"
                                        color: root.theme.sectionHeader
                                        font.pixelSize: 11
                                        font.bold: true
                                        Layout.fillWidth: true
                                    }
                                    Switch {
                                        palette.highlight: root.theme.accent
                                        id: reverbToggle
                                        Binding { target: reverbToggle; property: "checked"; value: root.studio.reverbEnabled }
                                        onToggled: root.studio.setEffects(checked, root.studio.chorusEnabled)
                                    }
                                }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    rowSpacing: 5
                                    columnSpacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Room size"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: reverbRoom
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 1
                                            stepSize: 0.01
                                            value: studio.reverbRoomSize
                                            onMoved: studio.setReverbParameters(value, studio.reverbDamping,
                                                studio.reverbWidth, studio.reverbLevel)
                                        }
                                        Label { text: studio.reverbRoomSize.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Damping"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: reverbDamping
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 1
                                            stepSize: 0.01
                                            value: studio.reverbDamping
                                            onMoved: studio.setReverbParameters(studio.reverbRoomSize, value,
                                                studio.reverbWidth, studio.reverbLevel)
                                        }
                                        Label { text: studio.reverbDamping.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Stereo width"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: reverbWidth
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 100
                                            stepSize: 1
                                            value: studio.reverbWidth
                                            onMoved: studio.setReverbParameters(studio.reverbRoomSize,
                                                studio.reverbDamping, value, studio.reverbLevel)
                                        }
                                        Label { text: Math.round(studio.reverbWidth) + "%"; color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Effect level"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: reverbLevel
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 1
                                            stepSize: 0.01
                                            value: studio.reverbLevel
                                            onMoved: studio.setReverbParameters(studio.reverbRoomSize,
                                                studio.reverbDamping, studio.reverbWidth, value)
                                        }
                                        Label { text: studio.reverbLevel.toFixed(2); color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                }
                            }
                        }

                        Frame {
                            Layout.fillWidth: true
                            padding: 8
                            background: Rectangle {
                                color: root.theme.surfaceDeep
                                radius: 6
                                border.color: root.theme.line
                            }
                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 6
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label {
                                        text: "CHORUS · FLUIDSYNTH"
                                        color: root.theme.sectionHeader
                                        font.pixelSize: 11
                                        font.bold: true
                                        Layout.fillWidth: true
                                    }
                                    Switch {
                                        palette.highlight: root.theme.accent
                                        id: chorusToggle
                                        Binding { target: chorusToggle; property: "checked"; value: root.studio.chorusEnabled }
                                        onToggled: root.studio.setEffects(root.studio.reverbEnabled, checked)
                                    }
                                }
                                GridLayout {
                                    Layout.fillWidth: true
                                    columns: 2
                                    rowSpacing: 5
                                    columnSpacing: 12

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Voices"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: chorusVoices
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 12
                                            stepSize: 1
                                            value: studio.chorusVoices
                                            onMoved: studio.setChorusParameters(Math.round(value), studio.chorusLevel,
                                                studio.chorusSpeed, studio.chorusDepth, studio.chorusType)
                                        }
                                        Label { text: String(studio.chorusVoices); color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Level"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: chorusLevel
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 10
                                            stepSize: 0.1
                                            value: studio.chorusLevel
                                            onMoved: studio.setChorusParameters(studio.chorusVoices, value,
                                                studio.chorusSpeed, studio.chorusDepth, studio.chorusType)
                                        }
                                        Label { text: studio.chorusLevel.toFixed(1); color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Rate"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: chorusSpeed
                                            Layout.fillWidth: true
                                            from: 0.1
                                            to: 5
                                            stepSize: 0.05
                                            value: studio.chorusSpeed
                                            onMoved: studio.setChorusParameters(studio.chorusVoices, studio.chorusLevel,
                                                value, studio.chorusDepth, studio.chorusType)
                                        }
                                        Label { text: studio.chorusSpeed.toFixed(2) + " Hz"; color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        Label { text: "Depth"; color: root.theme.textMuted; font.pixelSize: 11 }
                                        Slider {
                                            id: chorusDepth
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 21
                                            stepSize: 0.1
                                            value: studio.chorusDepth
                                            onMoved: studio.setChorusParameters(studio.chorusVoices, studio.chorusLevel,
                                                studio.chorusSpeed, value, studio.chorusType)
                                        }
                                        Label { text: studio.chorusDepth.toFixed(1) + " ms"; color: root.theme.textMain; font.pixelSize: 11 }
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "Waveform"; color: root.theme.textMuted; font.pixelSize: 11 }
                                    ComboBox {
                                        id: chorusWaveform
                                        Layout.preferredWidth: 150
                                        Layout.preferredHeight: 28
                                        model: ["Senoidal", "Triangular"]
                                        currentIndex: studio.chorusType
                                        onActivated: studio.setChorusParameters(studio.chorusVoices,
                                            studio.chorusLevel, studio.chorusSpeed, studio.chorusDepth, currentIndex)
                                    }
                                }
                            }
                        }

                        Label {
                            text: "Delay, EQ, Drive e Compressor não são módulos nativos deste caminho de efeitos do FluidSynth; não foram apresentados como controles funcionais."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Master DSP · Processamento"
                    title: "MASTER DSP · PROCESSAMENTO"
                    moduleId: "Master DSP · Processamento"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: "EQ · filtros · dinâmica · delay · estéreo · limiter"

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Label {
                            text: "CADEIA MASTER · PROCESSAMENTO REAL EM TEMPO DE ÁUDIO"
                            color: root.theme.sectionHeader
                            font.pixelSize: 10
                            font.bold: true
                        }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 2
                            columnSpacing: 12
                            Repeater {
                                model: [
                                    {key:"eq", label:"EQ 3 bandas"},
                                    {key:"filters", label:"Filtros HP / LP"},
                                    {key:"gate", label:"Noise Gate"},
                                    {key:"compressor", label:"Compressor"},
                                    {key:"drive", label:"Drive / Saturação"},
                                    {key:"delay", label:"Delay estéreo"},
                                    {key:"stereo", label:"Largura estéreo"},
                                    {key:"limiter", label:"Limiter de saída"}
                                ]
                                delegate: Switch {
                                    palette.highlight: root.theme.accent
                                    required property var modelData
                                    text: modelData.label
                                    checked: Boolean(root.studio.audioFxParameters[modelData.key])
                                    onToggled: root.studio.setAudioFxEnabled(modelData.key, checked)
                                    Layout.fillWidth: true
                                }
                            }
                        }
                        Label { text: "GANHO E FILTROS"; color: root.theme.sectionHeader; font.pixelSize: 10; font.bold: true }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 4
                            AudioFxControl { studio: root.studio; parameter: "inputGainDb"; caption: "Input gain (dB)"; from: -24; to: 24; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "outputGainDb"; caption: "Output gain (dB)"; from: -24; to: 12; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "highPassHz"; caption: "High-pass (Hz)"; from: 20; to: 1000; stepSize: 5; decimals: 0 }
                            AudioFxControl { studio: root.studio; parameter: "lowPassHz"; caption: "Low-pass (Hz)"; from: 1000; to: 20000; stepSize: 100; decimals: 0 }
                        }
                        Label { text: "EQUALIZADOR · 3 BANDAS"; color: root.theme.sectionHeader; font.pixelSize: 10; font.bold: true }
                        GridLayout {
                            Layout.fillWidth: true; columns: 3; columnSpacing: 10
                            AudioFxControl { studio: root.studio; parameter: "lowEqDb"; caption: "Low (dB)"; from: -12; to: 12; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "midEqDb"; caption: "Mid (dB)"; from: -12; to: 12; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "highEqDb"; caption: "High (dB)"; from: -12; to: 12; stepSize: 0.5 }
                        }
                        Label { text: "DINÂMICA E SATURAÇÃO"; color: root.theme.sectionHeader; font.pixelSize: 10; font.bold: true }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 14
                            AudioFxControl { studio: root.studio; parameter: "gateThresholdDb"; caption: "Gate threshold (dB)"; from: -80; to: -12; stepSize: 1 }
                            AudioFxControl { studio: root.studio; parameter: "compressorThresholdDb"; caption: "Comp. threshold (dB)"; from: -48; to: 0; stepSize: 1 }
                            AudioFxControl { studio: root.studio; parameter: "compressorRatio"; caption: "Compressor ratio"; from: 1; to: 20; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "compressorAttackMs"; caption: "Attack (ms)"; from: 0.1; to: 100; stepSize: 0.5 }
                            AudioFxControl { studio: root.studio; parameter: "compressorReleaseMs"; caption: "Release (ms)"; from: 10; to: 1000; stepSize: 5 }
                            AudioFxControl { studio: root.studio; parameter: "driveDb"; caption: "Drive (dB)"; from: 0; to: 24; stepSize: 0.5 }
                        }
                        Label { text: "TEMPO, ESTÉREO E SAÍDA"; color: root.theme.sectionHeader; font.pixelSize: 10; font.bold: true }
                        GridLayout {
                            Layout.fillWidth: true; columns: 2; columnSpacing: 14
                            AudioFxControl { studio: root.studio; parameter: "delayTimeMs"; caption: "Delay time (ms)"; from: 1; to: 1900; stepSize: 1; decimals: 0 }
                            AudioFxControl { studio: root.studio; parameter: "delayFeedback"; caption: "Feedback"; from: 0; to: 0.92; stepSize: 0.01; decimals: 2 }
                            AudioFxControl { studio: root.studio; parameter: "delayMix"; caption: "Delay mix"; from: 0; to: 1; stepSize: 0.01; decimals: 2 }
                            AudioFxControl { studio: root.studio; parameter: "stereoWidth"; caption: "Stereo width"; from: 0; to: 2; stepSize: 0.01; decimals: 2 }
                            AudioFxControl { studio: root.studio; parameter: "limiterCeilingDb"; caption: "Limiter ceiling (dB)"; from: -12; to: 0; stepSize: 0.1 }
                        }
                        Label {
                            text: "Peak " + root.studio.audioFxPeakDb.toFixed(1) + " dBFS   ·   RMS " + root.studio.audioFxRmsDb.toFixed(1) + " dBFS"
                            color: root.theme.textMain; font.pixelSize: 11; font.family: root.theme.technicalFont
                        }
                        Label {
                            text: "Reverb e Chorus permanecem no FluidSynth. Esta cadeia atua no master estéreo; processamento independente por faixa exige barramentos separados."
                            color: root.theme.textMuted; font.pixelSize: 10; wrapMode: Text.WordWrap; Layout.fillWidth: true
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Cenas / Snapshots"
                    title: "CENAS / SNAPSHOTS"
                    moduleId: "Cenas / Snapshots"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: appWindow.sceneNames.length + " cena(s)"

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Button {
                                text: "+ Nova cena"
                                enabled: studio.engineRunning
                                Layout.fillWidth: true
                                font.pixelSize: 11
                                onClicked: appWindow.openNewSceneDialog()
                            }
                            Button {
                                text: "Importar JSON"
                                Layout.fillWidth: true
                                font.pixelSize: 11
                                onClicked: studio.importScene()
                            }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.min(190, Math.max(64, contentHeight))
                            clip: true
                            spacing: 3
                            model: appWindow.sceneNames
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 7 }
                            delegate: Frame {
                                required property string modelData
                                width: ListView.view.width - 8
                                height: 42
                                padding: 4
                                background: Rectangle {
                                    color: appWindow.selectedScene === modelData
                                           ? root.theme.surfaceSelected : root.theme.surfaceRaised
                                    radius: 5
                                    border.color: appWindow.selectedScene === modelData
                                                  ? root.theme.accent : root.theme.line
                                }
                                RowLayout {
                                    anchors.fill: parent
                                    Label {
                                        text: modelData
                                        color: root.theme.textMain
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Button {
                                        text: appWindow.selectedScene === modelData ? "Ativa" : "Abrir"
                                        font.pixelSize: 11
                                        onClicked: {
                                            if (studio.loadScene(modelData))
                                                appWindow.selectedScene = modelData
                                        }
                                    }
                                    ToolButton {
                                        text: "⋯"
                                        Layout.preferredWidth: 24
                                        padding: 0
                                        onClicked: {
                                            appWindow.sceneToDelete = modelData
                                            appWindow.openDeleteSceneDialog()
                                        }
                                        ToolTip.visible: hovered
                                        ToolTip.text: "Excluir cena"
                                    }
                                    ToolButton {
                                        text: "R"
                                        Layout.preferredWidth: 22
                                        padding: 0
                                        font.pixelSize: 11
                                        onClicked: {
                                            appWindow.sceneToRename = modelData
                                            appWindow.openRenameSceneDialog()
                                        }
                                        ToolTip.visible: hovered
                                        ToolTip.text: "Renomear cena"
                                    }
                                    ToolButton {
                                        text: "D"
                                        Layout.preferredWidth: 22
                                        padding: 0
                                        font.pixelSize: 11
                                        onClicked: {
                                            appWindow.sceneToDuplicate = modelData
                                            appWindow.openDuplicateSceneDialog()
                                        }
                                        ToolTip.visible: hovered
                                        ToolTip.text: "Duplicar cena"
                                    }
                                    ToolButton {
                                        text: "E"
                                        Layout.preferredWidth: 22
                                        padding: 0
                                        font.pixelSize: 11
                                        onClicked: studio.exportScene(modelData)
                                        ToolTip.visible: hovered
                                        ToolTip.text: "Exportar cena"
                                    }
                                }
                            }
                        }
                        Label {
                            visible: appWindow.sceneNames.length === 0
                            text: "Nenhuma cena salva."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "SoundFonts & Presets"
                    title: "SOUNDFONTS & PRESETS"
                    moduleId: "SoundFonts & Presets"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: studio.soundFonts.length + " arquivo(s)"

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            ComboBox {
                                id: soundFontSelector
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                model: studio.soundFonts
                                currentIndex: {
                                    const name = root.soundFontChoice.length > 0
                                                 ? root.soundFontChoice : studio.activeSoundFont
                                    return Math.max(0, studio.soundFonts.indexOf(name))
                                }
                                font.pixelSize: 11
                                onActivated: {
                                    root.soundFontChoice = currentText
                                    studio.activateSoundFont(currentText)
                                    appWindow.currentPresetSoundFont = currentText
                                }
                            }
                            Button {
                                text: "+ SF2/SF3"
                                Layout.preferredHeight: 30
                                font.pixelSize: 11
                                onClicked: {
                                    studio.chooseSoundFont()
                                    root.soundFontChoice = studio.activeSoundFont
                                }
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: studio.activeSoundFont.length > 0
                                  ? "ATIVO · " + studio.activeSoundFont
                                  : "Nenhum SoundFont ativo"
                            color: studio.activeSoundFont.length > 0 ? root.theme.accentLight : root.theme.textMuted
                            font.pixelSize: 11
                            elide: Text.ElideMiddle
                        }
                        TextField {
                            id: presetFilterField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            placeholderText: "Filtrar presets..."
                            text: root.presetFilter
                            onTextChanged: root.presetFilter = text
                            font.pixelSize: 11
                        }
                        ListView {
                            id: presetResults
                            Layout.fillWidth: true
                            Layout.preferredHeight: 178
                            clip: true
                            spacing: 2
                            model: {
                                const fontName = root.soundFontChoice.length > 0
                                                 ? root.soundFontChoice : studio.activeSoundFont
                                return studio.presetsForSoundFont(fontName).map(function(preset, originalIndex) {
                                    const match = preset.match(/^(.*) · Banco (\d+) · Programa (\d+)$/)
                                    return {
                                        name: match ? match[1] : preset,
                                        bank: match ? match[2] : "",
                                        program: match ? match[3] : "",
                                        presetIndex: originalIndex
                                    }
                                }).filter(function(item) {
                                    const query = root.presetFilter.trim().toLowerCase()
                                    return query.length === 0 ||
                                           item.name.toLowerCase().indexOf(query) !== -1 ||
                                           String(item.bank).indexOf(query) !== -1 ||
                                           String(item.program).indexOf(query) !== -1
                                })
                            }
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 7 }
                            delegate: Button {
                                required property var modelData
                                width: ListView.view.width - 8
                                height: 30
                                enabled: root.selectedTrackIndex >= 0
                                onClicked: studio.selectPreset(root.selectedTrackIndex,
                                    root.soundFontChoice.length > 0 ? root.soundFontChoice : studio.activeSoundFont,
                                    modelData.presetIndex)
                                palette.buttonText: root.theme.textMain
                                contentItem: RowLayout {
                                    spacing: 5
                                    Label {
                                        text: modelData.name
                                        color: root.theme.textMain
                                        font.pixelSize: 11
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Label {
                                        text: "B:" + modelData.bank + " P:" + modelData.program
                                        color: root.theme.textMuted
                                        font.pixelSize: 11
                                        font.family: root.theme.technicalFont
                                    }
                                }
                                background: Rectangle {
                                    color: root.theme.surfaceRaised
                                    radius: 4
                                    border.color: root.theme.line
                                }
                            }
                        }
                        Label {
                            visible: presetResults.count === 0
                            text: studio.soundFonts.length === 0
                                  ? "Adicione um SF2/SF3 para listar presets."
                                  : "Nenhum preset encontrado para o filtro."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Áudio, MIDI & Roteamento"
                    title: "ÁUDIO, MIDI & ROTEAMENTO"
                    moduleId: "Áudio, MIDI & Roteamento"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: studio.midiDevices.length + " dispositivo(s)"

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: studio.midiInputRunning ? "MIDI ATIVO" : "MOTOR DESLIGADO"
                                color: studio.midiInputRunning ? root.theme.success : root.theme.textMuted
                                font.pixelSize: 11
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Atualizar"
                                font.pixelSize: 11
                                enabled: studio.engineRunning
                                onClicked: studio.refreshMidiDevices()
                            }
                        }
                        Repeater {
                            model: studio.midiDevices
                            delegate: Frame {
                                required property var modelData
                                Layout.fillWidth: true
                                Layout.preferredHeight: 75
                                padding: 6
                                background: Rectangle {
                                    color: root.theme.surfaceRaised
                                    radius: 5
                                    border.color: modelData.connected ? root.theme.successBorder : root.theme.line
                                }
                                ColumnLayout {
                                    anchors.fill: parent
                                    spacing: 3
                                    RowLayout {
                                        Layout.fillWidth: true
                                        Label {
                                            text: modelData.name
                                            color: root.theme.textMain
                                            font.pixelSize: 11
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Label {
                                            text: modelData.connected ? "Conectado" : "Desconectado"
                                            color: modelData.connected ? root.theme.success : root.theme.textMuted
                                            font.pixelSize: 11
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ComboBox {
                                            id: midiRouteSelector
                                            Layout.fillWidth: true
                                            Layout.minimumWidth: 155
                                            Layout.preferredHeight: 30
                                            font.pixelSize: 11
                                            model: ["Seguir canal MIDI", "Forçar MIDI 1","Forçar MIDI 2","Forçar MIDI 3","Forçar MIDI 4",
                                                    "Forçar MIDI 5","Forçar MIDI 6","Forçar MIDI 7","Forçar MIDI 8",
                                                    "Forçar MIDI 9","Forçar MIDI 10","Forçar MIDI 11","Forçar MIDI 12",
                                                    "Forçar MIDI 13","Forçar MIDI 14","Forçar MIDI 15","Forçar MIDI 16"]
                                            currentIndex: modelData.channel + 1
                                            onActivated: studio.setMidiDeviceChannel(modelData.id, currentIndex - 1)
                                            contentItem: Text {
                                                leftPadding: 8
                                                rightPadding: 22
                                                text: midiRouteSelector.currentText
                                                font: midiRouteSelector.font
                                                color: root.theme.textMain
                                                verticalAlignment: Text.AlignVCenter
                                                elide: Text.ElideRight
                                            }
                                            ToolTip.visible: hovered
                                            ToolTip.text: currentText
                                        }
                                        Button {
                                            text: modelData.connected ? "Desconectar" : "Conectar"
                                            Layout.preferredHeight: 28
                                            font.pixelSize: 11
                                            onClicked: modelData.connected
                                                     ? studio.disconnectMidiDevice(modelData.id)
                                                     : studio.connectMidiDevice(modelData.id)
                                        }
                                    }
                                }
                            }
                        }
                        Label {
                            visible: studio.midiDevices.length === 0
                            text: studio.engineRunning
                                  ? "Nenhuma porta MIDI detectada."
                                  : "Ligue o motor para listar os dispositivos MIDI."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "A seleção de saída de áudio, taxa de amostragem e buffer ainda não está exposta neste painel; o motor mantém a configuração atual."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "ATIVIDADE MIDI RECENTE"
                            color: root.theme.sectionHeader
                            font.pixelSize: 11
                            font.bold: true
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 100
                            clip: true
                            model: studio.recentMidiEvents
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 7 }
                            delegate: RowLayout {
                                required property var modelData
                                width: ListView.view.width - 8
                                height: 20
                                Label {
                                    text: modelData.time
                                    color: root.theme.textMuted
                                    font.pixelSize: 11
                                    font.family: root.theme.technicalFont
                                }
                                Label {
                                    text: "CH " + modelData.channel
                                    color: root.theme.accent
                                    font.pixelSize: 11
                                }
                                Label {
                                    text: modelData.text
                                    color: root.theme.textMain
                                    font.pixelSize: 11
                                    Layout.fillWidth: true
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    visible: root.activeModule === "Configurações do Estúdio"
                    title: "CONFIGURAÇÕES DO ESTÚDIO"
                    moduleId: "Configurações do Estúdio"
                    activeModule: root.activeModule
                    onSectionToggled: moduleId => root.moduleChangeRequested(moduleId)
                    summary: "Versão 0.4.0"

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Tema"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                            Label { text: "Grafite / Roxo"; color: root.theme.textMain; font.pixelSize: 11 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Idioma"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                            Label { text: "Português (Brasil)"; color: root.theme.textMain; font.pixelSize: 11 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Versão"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                            Label { text: "0.4.0"; color: root.theme.textMain; font.pixelSize: 11; font.family: root.theme.technicalFont }
                        }
                        Button {
                            text: "Sobre o FluidSynth Studio Linux"
                            Layout.fillWidth: true
                            font.pixelSize: 11
                            onClicked: appWindow.openAboutDialog()
                        }
                        Label {
                            text: "A instância FluidSynth do aplicativo é independente e não altera a biblioteca do sistema, Qsynth ou REAPER. Preferências avançadas e seleção de idioma ainda não estão disponíveis."
                            color: root.theme.textMuted
                            font.pixelSize: 11
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

    }
}
