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

    property int expandedSection: 0
    property string soundFontChoice: ""
    property string presetFilter: ""

    readonly property var selectedTrack: selectedTrackIndex >= 0 &&
                                         selectedTrackIndex < studio.tracks.length
                                         ? studio.tracks[selectedTrackIndex] : null
    readonly property bool hasLayer: selectedTrack !== null &&
                                     selectedTrack.layers.length > 0 &&
                                     selectedLayerIndex >= 0 &&
                                     selectedLayerIndex < selectedTrack.layers.length
    readonly property var selectedLayer: hasLayer ? selectedTrack.layers[selectedLayerIndex] : ({})

    signal selectLayerRequested(int index)

    onSelectedTrackIndexChanged: {
        appWindow.currentPresetTrack = selectedTrackIndex
        if (soundFontChoice.length === 0)
            soundFontChoice = studio.activeSoundFont
    }

    function displayPan(value) {
        return value < 0.48 ? "L " + Math.round((0.5 - value) * 200) :
               (value > 0.52 ? "R " + Math.round((value - 0.5) * 200) : "Center (0)")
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

    ColumnLayout {
        anchors.fill: parent
        spacing: 7

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: "INSPECTOR / RACK"
                color: root.theme.textMain
                font.pixelSize: 15
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Label {
                text: root.selectedTrack ? ("FAIXA " + (root.selectedTrackIndex + 1)) : "SEM FAIXA"
                color: root.theme.accent
                font.pixelSize: 10
                font.family: root.theme.technicalFont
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
                    title: "INSTRUMENTO & TIMBRE"
                    summary: root.hasLayer ? root.selectedLayer.preset : "Nenhum instrumento"
                    expanded: root.expandedSection === 0
                    onToggleRequested: root.expandedSection = root.expandedSection === 0 ? -1 : 0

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
                            visible: root.selectedTrack !== null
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
                                font.pixelSize: 9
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
                            font.pixelSize: 10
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
                            font.pixelSize: 9
                            elide: Text.ElideMiddle
                            Layout.fillWidth: true
                        }

                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Volume"; color: root.theme.textMuted; font.pixelSize: 10; Layout.preferredWidth: 55 }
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
                                font.pixelSize: 10
                                Layout.preferredWidth: 35
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Pan"; color: root.theme.textMuted; font.pixelSize: 10; Layout.preferredWidth: 55 }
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
                                font.pixelSize: 9
                                Layout.preferredWidth: 67
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Label {
                            visible: root.hasLayer
                            text: "ZONA DE TECLADO"
                            color: root.theme.sectionHeader
                            font.pixelSize: 9
                            font.bold: true
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "Início"; color: root.theme.textMuted; font.pixelSize: 9 }
                            SpinBox {
                                id: lowKey
                                Layout.fillWidth: true
                                from: 0
                                to: highKey.value
                                value: root.hasLayer ? root.selectedLayer.lowKey : 0
                                onValueModified: root.studio.setLayerKeyRange(
                                    root.selectedTrackIndex, root.selectedLayerIndex, value, highKey.value)
                            }
                            Label { text: "Fim"; color: root.theme.textMuted; font.pixelSize: 9 }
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
                            text: "TRIM DE EFEITOS DA CAMADA"
                            color: root.theme.sectionHeader
                            font.pixelSize: 9
                            font.bold: true
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "REV"; color: root.theme.textMuted; font.pixelSize: 9; Layout.preferredWidth: 30 }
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
                                font.pixelSize: 9
                                Layout.preferredWidth: 26
                            }
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Label { text: "CHO"; color: root.theme.textMuted; font.pixelSize: 9; Layout.preferredWidth: 30 }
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
                                font.pixelSize: 9
                                Layout.preferredWidth: 26
                            }
                        }
                        Label {
                            visible: root.hasLayer
                            text: "REV efetivo = faixa + (trim − 64) · CHO efetivo = faixa + trim"
                            color: root.theme.textMuted
                            font.pixelSize: 9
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
                                font.pixelSize: 9
                                onClicked: root.studio.setLayerMute(
                                    root.selectedTrackIndex, root.selectedLayerIndex, !root.selectedLayer.muted)
                            }
                            Button {
                                text: root.hasLayer && root.selectedLayer.solo ? "Solo ativo" : "Solo"
                                Layout.fillWidth: true
                                font.pixelSize: 9
                                onClicked: root.studio.setLayerSolo(
                                    root.selectedTrackIndex, root.selectedLayerIndex, !root.selectedLayer.solo)
                            }
                            Button {
                                text: "Testar"
                                Layout.fillWidth: true
                                font.pixelSize: 9
                                onClicked: root.studio.testLayer(root.selectedTrackIndex, root.selectedLayerIndex)
                            }
                        }
                        RowLayout {
                            visible: root.hasLayer
                            Layout.fillWidth: true
                            Button {
                                text: "Trocar preset"
                                Layout.fillWidth: true
                                font.pixelSize: 9
                                onClicked: root.appWindow.openReplacePresetDialog(
                                    root.selectedTrackIndex, root.selectedLayerIndex, root.selectedLayer.soundFont)
                            }
                            Button {
                                text: "Remover camada"
                                Layout.fillWidth: true
                                font.pixelSize: 9
                                onClicked: root.studio.removeLayer(root.selectedTrackIndex, root.selectedLayerIndex)
                                palette.buttonText: root.theme.dangerText
                            }
                        }

                        Label {
                            visible: root.selectedTrack !== null && root.selectedTrack.layers.length === 0
                            text: "Esta faixa ainda não tem instrumentos."
                            color: root.theme.textMuted
                            font.pixelSize: 10
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    title: "EFEITOS & ENVIOS · FX RACK"
                    summary: (studio.reverbEnabled ? "Reverb ligado" : "Reverb desligado") +
                             " · " + (studio.chorusEnabled ? "Chorus ligado" : "Chorus desligado")
                    expanded: root.expandedSection === 1
                    onToggleRequested: root.expandedSection = root.expandedSection === 1 ? -1 : 1

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Reverb global"; color: root.theme.textMain; font.pixelSize: 10; Layout.fillWidth: true }
                            Switch {
                                id: reverbToggle
                                Binding { target: reverbToggle; property: "checked"; value: root.studio.reverbEnabled }
                                onToggled: root.studio.setEffects(checked, root.studio.chorusEnabled)
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Chorus global"; color: root.theme.textMain; font.pixelSize: 10; Layout.fillWidth: true }
                            Switch {
                                id: chorusToggle
                                Binding { target: chorusToggle; property: "checked"; value: root.studio.chorusEnabled }
                                onToggled: root.studio.setEffects(root.studio.reverbEnabled, checked)
                            }
                        }
                        Label {
                            text: "Os parâmetros finos de Reverb e Chorus e os efeitos adicionais (EQ, filtro e compressor) ainda não estão conectados ao motor."
                            color: root.theme.textMuted
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    title: "CENAS / SNAPSHOTS"
                    summary: appWindow.sceneNames.length + " cena(s)"
                    expanded: root.expandedSection === 2
                    onToggleRequested: root.expandedSection = root.expandedSection === 2 ? -1 : 2

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Button {
                                text: "+ Nova cena"
                                enabled: studio.engineRunning
                                Layout.fillWidth: true
                                font.pixelSize: 9
                                onClicked: appWindow.openNewSceneDialog()
                            }
                            Button {
                                text: "Importar JSON"
                                Layout.fillWidth: true
                                font.pixelSize: 9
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
                                        font.pixelSize: 10
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Button {
                                        text: appWindow.selectedScene === modelData ? "Ativa" : "Abrir"
                                        font.pixelSize: 8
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
                                        font.pixelSize: 8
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
                                        font.pixelSize: 8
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
                                        font.pixelSize: 8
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
                            font.pixelSize: 10
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    title: "SOUNDFONTS & PRESETS"
                    summary: studio.soundFonts.length + " arquivo(s)"
                    expanded: root.expandedSection === 3
                    onToggleRequested: root.expandedSection = root.expandedSection === 3 ? -1 : 3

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
                                font.pixelSize: 9
                                onActivated: root.soundFontChoice = currentText
                            }
                            Button {
                                text: "+ SF2/SF3"
                                Layout.preferredHeight: 30
                                font.pixelSize: 9
                                onClicked: {
                                    studio.chooseSoundFont()
                                    root.soundFontChoice = studio.activeSoundFont
                                }
                            }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 92
                            clip: true
                            spacing: 2
                            model: studio.soundFonts
                            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; width: 7 }
                            delegate: Button {
                                required property string modelData
                                width: ListView.view.width - 8
                                height: 28
                                text: modelData
                                font.pixelSize: 9
                                onClicked: {
                                    root.soundFontChoice = modelData
                                    studio.activateSoundFont(modelData)
                                    appWindow.currentPresetSoundFont = modelData
                                }
                                palette.buttonText: studio.activeSoundFont === modelData
                                                    ? root.theme.accent : root.theme.textMain
                                background: Rectangle {
                                    color: studio.activeSoundFont === modelData
                                           ? root.theme.surfaceSelected : root.theme.surfaceDeep
                                    radius: 4
                                    border.color: studio.activeSoundFont === modelData
                                                  ? root.theme.accent : root.theme.line
                                }
                            }
                        }
                        TextField {
                            id: presetFilterField
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            placeholderText: "Filtrar presets..."
                            text: root.presetFilter
                            onTextChanged: root.presetFilter = text
                            font.pixelSize: 10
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
                                        font.pixelSize: 9
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Label {
                                        text: "B:" + modelData.bank + " P:" + modelData.program
                                        color: root.theme.textMuted
                                        font.pixelSize: 8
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
                            font.pixelSize: 9
                        }
                    }
                }

                InspectorSection {
                    width: parent.width
                    theme: root.theme
                    title: "ÁUDIO, MIDI & ROTEAMENTO"
                    summary: studio.midiDevices.length + " dispositivo(s)"
                    expanded: root.expandedSection === 4
                    onToggleRequested: root.expandedSection = root.expandedSection === 4 ? -1 : 4

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: studio.midiInputRunning ? "MIDI ATIVO" : "MOTOR DESLIGADO"
                                color: studio.midiInputRunning ? root.theme.success : root.theme.textMuted
                                font.pixelSize: 9
                            }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Atualizar"
                                font.pixelSize: 9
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
                                            font.pixelSize: 9
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                        Label {
                                            text: modelData.connected ? "Conectado" : "Desconectado"
                                            color: modelData.connected ? root.theme.success : root.theme.textMuted
                                            font.pixelSize: 8
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        ComboBox {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 28
                                            font.pixelSize: 8
                                            model: ["Seguir canal MIDI", "Forçar MIDI 1","Forçar MIDI 2","Forçar MIDI 3","Forçar MIDI 4",
                                                    "Forçar MIDI 5","Forçar MIDI 6","Forçar MIDI 7","Forçar MIDI 8",
                                                    "Forçar MIDI 9","Forçar MIDI 10","Forçar MIDI 11","Forçar MIDI 12",
                                                    "Forçar MIDI 13","Forçar MIDI 14","Forçar MIDI 15","Forçar MIDI 16"]
                                            currentIndex: modelData.channel + 1
                                            onActivated: studio.setMidiDeviceChannel(modelData.id, currentIndex - 1)
                                        }
                                        Button {
                                            text: modelData.connected ? "Desconectar" : "Conectar"
                                            Layout.preferredHeight: 28
                                            font.pixelSize: 8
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
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "A seleção de saída de áudio, taxa de amostragem e buffer ainda não está exposta neste painel; o motor mantém a configuração atual."
                            color: root.theme.textMuted
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                        Label {
                            text: "ATIVIDADE MIDI RECENTE"
                            color: root.theme.sectionHeader
                            font.pixelSize: 9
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
                                    font.pixelSize: 8
                                    font.family: root.theme.technicalFont
                                }
                                Label {
                                    text: "CH " + modelData.channel
                                    color: root.theme.accent
                                    font.pixelSize: 8
                                }
                                Label {
                                    text: modelData.text
                                    color: root.theme.textMain
                                    font.pixelSize: 8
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
                    title: "CONFIGURAÇÕES DO ESTÚDIO"
                    summary: "Versão 0.4.0"
                    expanded: root.expandedSection === 5
                    onToggleRequested: root.expandedSection = root.expandedSection === 5 ? -1 : 5

                    ColumnLayout {
                        Layout.fillWidth: true
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Tema"; color: root.theme.textMuted; font.pixelSize: 10; Layout.fillWidth: true }
                            Label { text: "Grafite / Âmbar"; color: root.theme.textMain; font.pixelSize: 10 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Idioma"; color: root.theme.textMuted; font.pixelSize: 10; Layout.fillWidth: true }
                            Label { text: "Português (Brasil)"; color: root.theme.textMain; font.pixelSize: 10 }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "Versão"; color: root.theme.textMuted; font.pixelSize: 10; Layout.fillWidth: true }
                            Label { text: "0.4.0"; color: root.theme.textMain; font.pixelSize: 10; font.family: root.theme.technicalFont }
                        }
                        Button {
                            text: "Sobre o FluidSynth Studio Linux"
                            Layout.fillWidth: true
                            font.pixelSize: 9
                            onClicked: appWindow.openAboutDialog()
                        }
                        Label {
                            text: "A instância FluidSynth do aplicativo é independente e não altera a biblioteca do sistema, Qsynth ou REAPER. Preferências avançadas e seleção de idioma ainda não estão disponíveis."
                            color: root.theme.textMuted
                            font.pixelSize: 9
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }
            }
        }

    }
}
