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

                InstrumentEditorPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                EnvelopePanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                FilterPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                LfoPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                EffectsRackPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                MasterFxPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    active: root.activeModule === "Master DSP · Processamento"
                }

                ScenesPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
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

                AudioMidiPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }

                StudioSettingsPanel {
                    width: parent.width
                    studio: root.studio
                    theme: root.theme
                    appWindow: root.appWindow
                    selectedTrackIndex: root.selectedTrackIndex
                    selectedLayerIndex: root.selectedLayerIndex
                    selectedTrack: root.selectedTrack
                    selectedLayer: root.selectedLayer
                    hasLayer: root.hasLayer
                    activeModule: root.activeModule
                    onModuleChangeRequested: moduleId => root.moduleChangeRequested(moduleId)
                    onSelectLayerRequested: index => root.selectLayerRequested(index)
                }
            }
        }

    }
}
