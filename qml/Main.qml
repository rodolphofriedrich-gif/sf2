import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1360
    height: 760
    minimumWidth: 1150
    minimumHeight: 670
    visible: true
    title: "FluidSynth Studio Linux"
    color: window.theme.background
    palette.highlight: window.theme.accent
    property QtObject theme: StudioTheme {}
    property var controller: studio

    property string selectedScene: ""
    property string activeInspectorModule: studio.lastInspectorModule
    property string activeWorkspace: workspaceForModule(studio.lastInspectorModule)
    property int currentPresetTrack: 0
    property int currentPresetLayerIndex: -1
    property bool currentPresetReplace: false
    property string currentPresetSoundFont: ""
    property string sceneToDelete: ""
    property string sceneToRename: ""
    property string sceneToDuplicate: ""
    property var sceneNames: studio.scenes
    property bool uiInitialized: false
    property bool footerKeyboardVisible: false
    property int footerKeyboardChannel: 0
    property bool midiActivityPulse: false
    readonly property var activeTrackData: mixerPage.selectedTrackIndex >= 0 && mixerPage.selectedTrackIndex < studio.tracks.length
                                           ? studio.tracks[mixerPage.selectedTrackIndex] : null
    readonly property var activeLayerData: activeTrackData && mixerPage.selectedLayerIndex >= 0 && mixerPage.selectedLayerIndex < activeTrackData.layers.length
                                           ? activeTrackData.layers[mixerPage.selectedLayerIndex] : null

    onActiveInspectorModuleChanged: {
        activeWorkspace = workspaceForModule(activeInspectorModule)
        if (uiInitialized)
            studio.saveUiState(activeInspectorModule,
                               mixerPage.selectedTrackIndex,
                               mixerPage.selectedLayerIndex)
    }

    function workspaceForModule(moduleId) {
        if (moduleId === "Envelope · Amp ADSR" || moduleId === "Filtro · Low-Pass / Modulação" ||
            moduleId === "LFO · Vibrato" || moduleId === "Instrumento & Timbre")
            return "Som / Camada"
        if (moduleId === "Efeitos & Envios · FX Rack" || moduleId === "Master DSP · Processamento")
            return "FX & Master"
        if (moduleId === "SoundFonts & Presets") return "SoundFonts"
        if (moduleId === "Áudio, MIDI & Roteamento") return "Áudio & MIDI"
        if (moduleId === "Cenas / Snapshots" || moduleId === "Configurações do Estúdio") return "Projeto"
        return "Mixer"
    }

    function moduleForWorkspace(workspaceId) {
        switch (workspaceId) {
        case "Mixer": return "Mixer"
        case "Som / Camada": return "Instrumento & Timbre"
        case "FX & Master": return "Efeitos & Envios · FX Rack"
        case "SoundFonts": return "SoundFonts & Presets"
        case "Áudio & MIDI": return "Áudio, MIDI & Roteamento"
        case "Projeto": return "Cenas / Snapshots"
        default: return activeInspectorModule
        }
    }

    function selectWorkspace(workspaceId) {
        activeWorkspace = workspaceId
        activeInspectorModule = moduleForWorkspace(workspaceId)
    }
    readonly property color panel: theme.surface
    readonly property color panelRaised: theme.surfaceRaised
    readonly property color line: theme.line
    readonly property color textMain: theme.textMain
    readonly property color textMuted: theme.textMuted
    readonly property color amber: theme.accent
    readonly property color accent: theme.accent
    readonly property color success: theme.success

    header: StudioHeader {
        studio: window.controller
        theme: window.theme
        selectedTrackIndex: mixerPage.selectedTrackIndex
        trackCount: window.controller.tracks.length
        activeWorkspace: window.activeWorkspace
        onWorkspaceSelected: workspaceId => window.selectWorkspace(workspaceId)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 10
        spacing: 7

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 42
            radius: 7
            color: window.theme.surface
            border.color: window.theme.line
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 12
                Label {
                    text: "FAIXA"
                    color: window.theme.textMuted
                    font.pixelSize: 9
                    font.bold: true
                }
                Label {
                    text: window.activeTrackData ? (window.activeTrackData.name + "  ·  " + (mixerPage.selectedTrackIndex + 1)) : "Nenhuma faixa"
                    color: window.theme.textMain
                    font.pixelSize: 12
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.maximumWidth: 210
                }
                Rectangle { width: 1; height: 22; color: window.theme.line }
                Label { text: "CAMADA"; color: window.theme.textMuted; font.pixelSize: 9; font.bold: true }
                Label {
                    text: window.activeLayerData
                          ? ((window.activeLayerData.preset || "Camada") + "  ·  " + (mixerPage.selectedLayerIndex + 1))
                          : "Sem instrumento"
                    color: window.activeLayerData ? window.theme.accentLight : window.theme.textMuted
                    font.pixelSize: 11
                    elide: Text.ElideRight
                    Layout.maximumWidth: 290
                }
                Rectangle { width: 1; height: 22; color: window.theme.line }
                Label { text: "CANAL MIDI"; color: window.theme.textMuted; font.pixelSize: 9; font.bold: true }
                Label {
                    text: window.activeTrackData
                          ? (window.activeTrackData.midiChannel < 0 ? "TODOS" : ("0" + (window.activeTrackData.midiChannel + 1)).slice(-2))
                          : "—"
                    color: window.theme.textMain
                    font.pixelSize: 12
                    font.family: window.theme.technicalFont
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    width: 8; height: 8; radius: 4
                    color: window.midiActivityPulse ? window.theme.success : window.theme.lineStrong
                }
                Label {
                    text: window.midiActivityPulse ? "MIDI ATIVO" : (studio.midiInputRunning ? "MIDI CONECTADO" : "MIDI INATIVO")
                    color: window.midiActivityPulse ? window.theme.success : window.theme.textMuted
                    font.pixelSize: 9
                    font.bold: true
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: Math.max(0, ["Mixer", "Som / Camada", "FX & Master", "SoundFonts", "Áudio & MIDI", "Projeto"].indexOf(window.activeWorkspace))

            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 9
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                MixerPage {
                    id: mixerPage
                    anchors.fill: parent
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
            }
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 12
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                SoundLayerWorkspace {
                    anchors.fill: parent
                    studio: window.controller
                    theme: window.theme
                    appWindow: window
                    selectedTrackIndex: mixerPage.selectedTrackIndex
                    selectedLayerIndex: mixerPage.selectedLayerIndex
                }
            }
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 12
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                FxMasterWorkspace {
                    anchors.fill: parent
                    studio: window.controller
                    theme: window.theme
                    appWindow: window
                    selectedTrackIndex: mixerPage.selectedTrackIndex
                    selectedLayerIndex: mixerPage.selectedLayerIndex
                }
            }
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 12
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                SoundFontsWorkspace {
                    anchors.fill: parent
                    studio: window.controller
                    theme: window.theme
                    appWindow: window
                    selectedTrackIndex: mixerPage.selectedTrackIndex
                    selectedLayerIndex: mixerPage.selectedLayerIndex
                }
            }
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 12
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                AudioMidiWorkspace {
                    anchors.fill: parent
                    studio: window.controller
                    theme: window.theme
                    appWindow: window
                    selectedTrackIndex: mixerPage.selectedTrackIndex
                    selectedLayerIndex: mixerPage.selectedLayerIndex
                }
            }
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                padding: 12
                background: Rectangle {
                    color: window.theme.canvasBg
                    radius: 10
                    border.color: window.theme.canvasBorder
                }
                ProjectWorkspace {
                    anchors.fill: parent
                    studio: window.controller
                    theme: window.theme
                    appWindow: window
                    selectedTrackIndex: mixerPage.selectedTrackIndex
                    selectedLayerIndex: mixerPage.selectedLayerIndex
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: window.footerKeyboardVisible ? 116 : 44
            radius: 7
            color: window.theme.surface
            border.color: window.theme.line
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 7
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    Button {
                        text: window.footerKeyboardVisible ? "OCULTAR TECLADO" : "TECLADO VIRTUAL"
                        Layout.preferredHeight: 28
                        font.pixelSize: 9
                        onClicked: window.footerKeyboardVisible = !window.footerKeyboardVisible
                        palette.buttonText: window.theme.textMain
                        background: Rectangle { radius: 5; color: window.theme.surfaceRaised; border.color: window.theme.line }
                    }
                    Label { text: "CANAL"; color: window.theme.textMuted; font.pixelSize: 9 }
                    ComboBox {
                        Layout.preferredWidth: 105
                        Layout.preferredHeight: 28
                        font.pixelSize: 10
                        model: ["Canal 1","Canal 2","Canal 3","Canal 4","Canal 5","Canal 6","Canal 7","Canal 8",
                                "Canal 9","Canal 10","Canal 11","Canal 12","Canal 13","Canal 14","Canal 15","Canal 16"]
                        currentIndex: window.footerKeyboardChannel
                        onActivated: window.footerKeyboardChannel = currentIndex
                    }
                    Rectangle { width: 1; height: 20; color: window.theme.line }
                    Label {
                        text: "ÁUDIO 44,1 kHz · DRIVER PADRÃO"
                        color: window.theme.textMuted
                        font.pixelSize: 9
                    }
                    Rectangle { width: 1; height: 20; color: window.theme.line }
                    Label {
                        text: studio.recentMidiEvents.length > 0
                              ? "MIDI " + studio.recentMidiEvents[0].channel + "  ·  " + studio.recentMidiEvents[0].text
                              : "Aguardando atividade MIDI"
                        color: studio.recentMidiEvents.length > 0 ? window.theme.accentLight : window.theme.textMuted
                        font.pixelSize: 10
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }
                    Label {
                        text: studio.engineRunning ? "MOTOR ATIVO" : "MOTOR PARADO"
                        color: studio.engineRunning ? window.theme.success : window.theme.danger
                        font.pixelSize: 9
                        font.bold: true
                    }
                }
                OnScreenKeyboard {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: window.footerKeyboardVisible
                    studio: window.controller
                    midiChannel: window.footerKeyboardChannel
                }
            }
        }
    }

    Timer {
        id: midiActivityTimer
        interval: 850
        repeat: false
        onTriggered: window.midiActivityPulse = false
    }

    function openPresetDialog() {
        var selected = window.currentPresetSoundFont
        if (studio.soundFonts.indexOf(selected) < 0)
            selected = studio.activeSoundFont
        if (studio.soundFonts.indexOf(selected) < 0)
            selected = studio.soundFonts.length > 0 ? studio.soundFonts[0] : ""
        window.currentPresetSoundFont = selected
        Qt.callLater(function() { presetDialog.open() })
    }

    function openReplacePresetDialog(trackIndex, layerIndex, soundFont) {
        window.currentPresetTrack = trackIndex
        window.currentPresetLayerIndex = layerIndex
        window.currentPresetReplace = true
        window.currentPresetSoundFont = soundFont
        openPresetDialog()
    }

    function applyPresetSelection(presetIndex) {
        if (window.currentPresetReplace) {
            studio.replaceLayerPreset(window.currentPresetTrack,
                                       window.currentPresetLayerIndex,
                                       window.currentPresetSoundFont,
                                       presetIndex)
        } else {
            studio.selectPreset(window.currentPresetTrack,
                                window.currentPresetSoundFont,
                                presetIndex)
            // Seleciona automaticamente a camada recém-adicionada (última).
            const trackIndex = window.currentPresetTrack
            if (trackIndex >= 0 && trackIndex < studio.tracks.length) {
                const count = studio.tracks[trackIndex].layers.length
                if (count > 0)
                    mixerPage.selectedLayerIndex = count - 1
            }
        }
        presetDialog.close()
    }

    function openNewSceneDialog() { sceneDialog.open() }
    function openDeleteSceneDialog() { deleteSceneDialog.open() }
    function openRenameSceneDialog() { sceneRenameDialog.open() }
    function openDuplicateSceneDialog() { sceneDuplicateDialog.open() }
    function openAboutDialog() { aboutDialog.open() }

    Shortcut { sequence: "Ctrl+S"; onActivated: window.openNewSceneDialog() }
    Shortcut { sequence: "Ctrl+O"; onActivated: studio.chooseSoundFont() }
    Shortcut { sequence: "Ctrl+L"; onActivated: studio.engineRunning ? studio.stopEngine() : studio.startEngine() }
    Shortcut { sequence: "F5"; onActivated: studio.refreshMidiDevices() }
    Shortcut {
        sequence: "Delete"
        enabled: window.selectedScene.length > 0 && !sceneDialog.visible && !deleteSceneDialog.visible && !sceneRenameDialog.visible && !sceneDuplicateDialog.visible
        onActivated: {
            window.sceneToDelete = window.selectedScene
            window.openDeleteSceneDialog()
        }
    }

    Connections {
        target: studio
        function onMidiEventReceived(type, channel, data1, data2) {
            window.midiActivityPulse = true
            midiActivityTimer.restart()
        }
        function onErrorOccurred(title, message) {
            errorDialog.title = title
            errorMessageLabel.text = message
            errorDialog.open()
        }
        function onTracksChanged() {
            if (studio.tracks.length > 0)
                window.currentPresetTrack = Math.max(0, Math.min(window.currentPresetTrack,
                                                                 studio.tracks.length - 1))
        }
        function onSessionUiStateChanged() {
            window.activeInspectorModule = studio.lastInspectorModule
            mixerPage.restoreSavedUiState()
        }
    }

    Component.onCompleted: uiInitialized = true

    DropArea {
        anchors.fill: parent
        z: 100
        onEntered: function(drag) { drag.accept(Qt.CopyAction) }
        onDropped: function(drop) {
            for (let i = 0; i < drop.urls.length; ++i) {
                const path = drop.urls[i].toLocalFile()
                if (/\.(sf2|sf3)$/i.test(path))
                    studio.loadSoundFont(path)
            }
            drop.acceptProposedAction()
        }
    }

    Dialog {
        id: errorDialog
        modal: true
        width: Math.min(window.width * 0.55, 480)
        title: "Erro"
        standardButtons: Dialog.Ok
        anchors.centerIn: parent
        contentItem: Label {
            id: errorMessageLabel
            color: window.textMain
            wrapMode: Text.WordWrap
        }
    }

    Dialog {
        id: aboutDialog
        modal: true
        width: Math.min(window.width * 0.62, 520)
        title: "Sobre o FluidSynth Studio Linux"
        standardButtons: Dialog.Ok
        anchors.centerIn: parent
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: "FluidSynth Studio Linux " + Qt.application.version; color: window.textMain; font.pixelSize: 18; font.bold: true }
            Label {
                Layout.fillWidth: true
                text: "Workstation MIDI para instrumentos SoundFont, construída com Qt 6, QML e FluidSynth."
                color: window.textMuted
                wrapMode: Text.WordWrap
            }
            Label {
                Layout.fillWidth: true
                text: "Repositório: github.com/rodolphofriedrich-gif/sf2"
                color: window.accent
                wrapMode: Text.WrapAnywhere
            }
            Label {
                Layout.fillWidth: true
                text: "O aplicativo utiliza uma instância própria do FluidSynth e não substitui a biblioteca do sistema."
                color: window.textMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    Dialog {
        id: deleteSceneDialog
        modal: true
        width: 360
        height: 150
        title: "Excluir cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onAccepted: {
            studio.deleteScene(window.sceneToDelete)
            if (window.selectedScene === window.sceneToDelete)
                window.selectedScene = ""
            window.sceneToDelete = ""
        }
        contentItem: Label {
            text: "Deseja excluir a cena '" + window.sceneToDelete + "'?"
            color: window.textMain
            wrapMode: Text.WordWrap
        }
    }

    Dialog {
        id: sceneRenameDialog
        modal: true
        title: "Renomear cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onOpened: sceneRenameField.text = window.sceneToRename
        onAccepted: {
            if (studio.renameScene(window.sceneToRename, sceneRenameField.text) &&
                window.selectedScene === window.sceneToRename)
                window.selectedScene = sceneRenameField.text.trim()
            window.sceneToRename = ""
            sceneRenameField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Novo nome"; color: window.textMain }
            TextField {
                id: sceneRenameField
                Layout.fillWidth: true
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneRenameDialog.accept()
            }
        }
    }

    Dialog {
        id: sceneDuplicateDialog
        modal: true
        title: "Duplicar cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onOpened: sceneDuplicateField.text = window.sceneToDuplicate + "_copia"
        onAccepted: {
            studio.duplicateScene(window.sceneToDuplicate, sceneDuplicateField.text)
            window.sceneToDuplicate = ""
            sceneDuplicateField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Nome da cópia"; color: window.textMain }
            TextField {
                id: sceneDuplicateField
                Layout.fillWidth: true
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneDuplicateDialog.accept()
            }
        }
    }

    Dialog {
        id: presetDialog
        modal: true
        title: ""
        standardButtons: Dialog.NoButton
        anchors.centerIn: parent
        width: Math.min(window.width * 0.84, 760)
        height: Math.min(window.height * 0.82, 680)
        padding: 14
        closePolicy: Popup.CloseOnEscape
        onClosed: {
            window.currentPresetReplace = false
            window.currentPresetLayerIndex = -1
        }
        onOpened: {
            if (studio.soundFonts.indexOf(window.currentPresetSoundFont) < 0)
                window.currentPresetSoundFont = studio.activeSoundFont.length > 0
                    ? studio.activeSoundFont
                    : (studio.soundFonts.length > 0 ? studio.soundFonts[0] : "")
            presetFilter.clear()
            Qt.callLater(function() { presetFilter.forceActiveFocus() })
        }

        background: Rectangle {
            color: window.theme.surfaceRaised
            radius: 11
            border.color: window.theme.lineStrong
        }

        contentItem: ColumnLayout {
            spacing: 9

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "SELECIONAR PRESET"
                    color: window.theme.sectionHeader
                    font.pixelSize: 18
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Label {
                    text: (studio.tracks[window.currentPresetTrack]
                           ? studio.tracks[window.currentPresetTrack].name : "FAIXA") +
                          " · " + (window.currentPresetTrack + 1)
                    color: window.accent
                    font.pixelSize: 12
                    font.family: window.theme.technicalFont
                }
                Button {
                    text: "✕"
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 32
                    font.pixelSize: 15
                    onClicked: presetDialog.close()
                    palette.buttonText: window.textMain
                    background: Rectangle {
                        color: window.theme.surface
                        radius: 6
                        border.color: parent.visualFocus ? window.accent : window.line
                        border.width: parent.visualFocus ? 2 : 1
                    }
                    ToolTip.visible: hovered
                    ToolTip.text: "Fechar seletor de presets"
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                ComboBox {
                    id: presetSoundFontSelector
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    model: studio.soundFonts
                    currentIndex: Math.max(0, studio.soundFonts.indexOf(window.currentPresetSoundFont))
                    font.pixelSize: 12
                    onActivated: {
                        window.currentPresetSoundFont = currentText
                        presetList.positionViewAtBeginning()
                    }
                    palette.buttonText: window.textMain
                    background: Rectangle {
                        color: window.theme.surfaceDeep
                        radius: 6
                        border.color: presetSoundFontSelector.visualFocus ? window.accent : window.line
                        border.width: presetSoundFontSelector.visualFocus ? 2 : 1
                    }
                }
                Button {
                    text: "Carregar SF2/SF3"
                    Layout.preferredHeight: 36
                    font.pixelSize: 11
                    onClicked: {
                        studio.chooseSoundFont()
                        if (studio.soundFonts.length > 0)
                            window.currentPresetSoundFont = studio.activeSoundFont
                    }
                    palette.buttonText: window.theme.textStrong
                    background: Rectangle {
                        color: window.theme.buttonBg
                        radius: 6
                        border.color: parent.visualFocus ? window.textStrong : window.theme.buttonBorder
                        border.width: parent.visualFocus ? 2 : 1
                    }
                }
            }

            TextField {
                id: presetFilter
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                placeholderText: "Buscar instrumento, banco ou programa..."
                color: window.textMain
                placeholderTextColor: window.textMuted
                font.pixelSize: 12
                background: Rectangle {
                    color: window.theme.surfaceDeep
                    radius: 6
                    border.color: presetFilter.activeFocus ? window.accent : window.line
                    border.width: presetFilter.activeFocus ? 2 : 1
                }
                Keys.onDownPressed: {
                    if (presetList.count > 0) {
                        presetList.currentIndex = 0
                        presetList.forceActiveFocus()
                    }
                }
                Keys.onEscapePressed: presetDialog.close()
            }

            ListView {
                id: presetList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                focus: true
                activeFocusOnTab: true
                keyNavigationEnabled: true
                model: studio.presetsForSoundFont(window.currentPresetSoundFont).map(function(preset, originalIndex) {
                    const match = preset.match(/^(.*) · Banco (\d+) · Programa (\d+)$/)
                    return {
                        name: match ? match[1] : preset,
                        bank: match ? match[2] : "",
                        program: match ? match[3] : "",
                        presetIndex: originalIndex
                    }
                }).filter(function(item) {
                    const query = presetFilter.text.trim().toLowerCase()
                    return query.length === 0 ||
                           item.name.toLowerCase().indexOf(query) !== -1 ||
                           String(item.bank).indexOf(query) !== -1 ||
                           String(item.program).indexOf(query) !== -1
                })
                ScrollBar.vertical: StudioScrollBar { theme: window.theme }
                Keys.onReturnPressed: {
                    if (currentIndex >= 0 && currentIndex < count) {
                        const item = currentItem ? currentItem.modelData : null
                        if (!item) return
                        window.applyPresetSelection(item.presetIndex)
                    }
                }
                Keys.onEnterPressed: {
                    if (currentIndex >= 0 && currentIndex < count) {
                        const item = currentItem ? currentItem.modelData : null
                        if (!item) return
                        window.applyPresetSelection(item.presetIndex)
                    }
                }

                delegate: Button {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 38
                    font.pixelSize: 12
                    onClicked: window.applyPresetSelection(modelData.presetIndex)
                    palette.buttonText: window.textMain
                    contentItem: RowLayout {
                        spacing: 8
                        Label {
                            text: modelData.name
                            color: window.textMain
                            font.pixelSize: 12
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "B:" + modelData.bank + "  P:" + modelData.program
                            color: window.theme.sectionHeader
                            font.pixelSize: 11
                            font.family: window.theme.technicalFont
                            padding: 5
                            background: Rectangle {
                                color: window.theme.surfaceDeep
                                radius: 4
                                border.color: window.line
                            }
                        }
                    }
                    background: Rectangle {
                        color: parent.down ? window.theme.accentSoft : window.panelRaised
                        radius: 5
                        border.color: parent.visualFocus ? window.accent : window.line
                        border.width: parent.visualFocus ? 2 : 1
                    }
                }
            }

            Label {
                visible: presetList.count === 0
                Layout.fillWidth: true
                text: studio.soundFonts.length === 0
                      ? "Carregue um SoundFont para visualizar os presets."
                      : "Nenhum preset corresponde ao filtro informado."
                color: window.textMuted
                font.pixelSize: 12
                horizontalAlignment: Text.AlignHCenter
            }

            Rectangle { Layout.fillWidth: true; height: 1; color: window.line }

            RowLayout {
                Layout.fillWidth: true
                Label {
                    text: "Destino: " + (window.currentPresetTrack + 1) +
                          " · " + (studio.tracks[window.currentPresetTrack]
                                   ? studio.tracks[window.currentPresetTrack].name : "Faixa")
                    color: window.accent
                    font.pixelSize: 12
                    font.bold: true
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }
                Button {
                    text: "Fechar"
                    Layout.minimumWidth: 88
                    Layout.minimumHeight: 34
                    font.pixelSize: 11
                    onClicked: presetDialog.close()
                    palette.buttonText: window.textMain
                    background: Rectangle {
                        color: window.theme.surface
                        radius: 6
                        border.color: parent.visualFocus ? window.accent : window.line
                        border.width: parent.visualFocus ? 2 : 1
                    }
                }
            }
        }
    }

    Dialog {
        id: sceneDialog
        modal: true
        title: "Salvar nova cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onAccepted: {
            studio.saveScene(sceneNameField.text)
            sceneNameField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Nome da cena"; color: window.textMain }
            TextField {
                id: sceneNameField
                Layout.fillWidth: true
                placeholderText: "Ex.: Piano e cordas"
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneDialog.accept()
            }
        }
    }
}
