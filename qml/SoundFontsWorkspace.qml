import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property var theme
    required property var appWindow
    required property int selectedTrackIndex
    required property int selectedLayerIndex
    property bool replaceActiveLayer: false
    property string soundFontChoice: ""
    property string presetFilter: ""

    readonly property var selectedTrack: selectedTrackIndex >= 0 && selectedTrackIndex < studio.tracks.length
                                         ? studio.tracks[selectedTrackIndex] : null
    readonly property bool hasLayer: selectedTrack !== null && selectedLayerIndex >= 0 &&
                                     selectedLayerIndex < selectedTrack.layers.length
    readonly property string selectedSoundFont: soundFontChoice.length > 0
                                                ? soundFontChoice : studio.activeSoundFont

    function refreshChoice() {
        if (studio.soundFonts.indexOf(soundFontChoice) < 0)
            soundFontChoice = studio.activeSoundFont
        if (soundFontChoice.length === 0 && studio.soundFonts.length > 0)
            soundFontChoice = studio.soundFonts[0]
    }

    onSelectedTrackIndexChanged: refreshChoice()
    onSelectedLayerIndexChanged: { if (!hasLayer) replaceActiveLayer = false }
    onHasLayerChanged: { if (!hasLayer) replaceActiveLayer = false }
    Connections {
        target: root.studio
        function onSoundFontsChanged() { root.refreshChoice() }
    }
    Component.onCompleted: refreshChoice()

    Flickable {
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: StudioScrollBar { theme: root.theme }

        ColumnLayout {
            id: content
            width: parent.width
            spacing: 10

            InspectorSection {
                Layout.fillWidth: true
                theme: root.theme
                title: "SOUNDFONTS & PRESETS"
                moduleId: "SoundFonts & Presets"
                activeModule: "SoundFonts & Presets"
                summary: root.studio.soundFonts.length + " arquivo(s)"

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        ComboBox {
                            id: soundFontSelector
                            Layout.fillWidth: true
                            Layout.preferredHeight: 34
                            model: root.studio.soundFonts
                            font.pixelSize: 11
                            Binding {
                                target: soundFontSelector
                                property: "currentIndex"
                                value: Math.max(0, root.studio.soundFonts.indexOf(root.selectedSoundFont))
                                when: !soundFontSelector.popup.visible
                            }
                            onActivated: {
                                root.soundFontChoice = currentText
                                root.studio.activateSoundFont(currentText)
                                root.appWindow.currentPresetSoundFont = currentText
                            }
                        }
                        Button {
                            text: "+ SF2/SF3"
                            Layout.preferredHeight: 34
                            onClicked: {
                                root.studio.chooseSoundFont()
                                Qt.callLater(root.refreshChoice)
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.studio.activeSoundFont.length > 0
                              ? "ATIVO · " + root.studio.activeSoundFont : "Nenhum SoundFont ativo"
                        color: root.studio.activeSoundFont.length > 0 ? root.theme.accentLight : root.theme.textMuted
                        font.pixelSize: 11
                        elide: Text.ElideMiddle
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "DESTINO"
                            color: root.theme.textMuted
                            font.pixelSize: 10
                            font.bold: true
                        }
                        ComboBox {
                            id: presetTarget
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            model: ["Adicionar como nova camada", "Substituir camada ativa"]
                            enabled: root.selectedTrackIndex >= 0
                            Binding {
                                target: presetTarget
                                property: "currentIndex"
                                value: root.replaceActiveLayer ? 1 : 0
                                when: !presetTarget.popup.visible
                            }
                            onActivated: root.replaceActiveLayer = currentIndex === 1 && root.hasLayer
                        }
                        Label {
                            text: root.hasLayer ? "CAMADA " + (root.selectedLayerIndex + 1) : "SEM CAMADA"
                            color: root.hasLayer ? root.theme.accentLight : root.theme.textMuted
                            font.pixelSize: 9
                        }
                    }
                    TextField {
                        Layout.fillWidth: true
                        placeholderText: "Filtrar por nome, banco ou programa..."
                        text: root.presetFilter
                        onTextChanged: root.presetFilter = text
                        font.pixelSize: 12
                    }
                    ListView {
                        id: presetResults
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(440, Math.max(100, contentHeight))
                        clip: true
                        spacing: 3
                        model: {
                            const fontName = root.selectedSoundFont
                            return root.studio.presetsForSoundFont(fontName).map(function(preset, originalIndex) {
                                const match = preset.match(/^(.*) · Banco (\d+) · Programa (\d+)$/)
                                return {
                                    name: match ? match[1] : preset,
                                    bank: match ? match[2] : "0",
                                    program: match ? match[3] : "0",
                                    presetIndex: originalIndex
                                }
                            }).filter(function(item) {
                                const query = root.presetFilter.trim().toLowerCase()
                                return query.length === 0 || item.name.toLowerCase().indexOf(query) !== -1 ||
                                       String(item.bank).indexOf(query) !== -1 ||
                                       String(item.program).indexOf(query) !== -1
                            })
                        }
                        ScrollBar.vertical: StudioScrollBar { theme: root.theme }
                        delegate: Button {
                            required property var modelData
                            width: ListView.view.width - 8
                            height: 34
                            enabled: root.selectedTrackIndex >= 0 && root.selectedSoundFont.length > 0 && (!root.replaceActiveLayer || root.hasLayer)
                            onClicked: {
                                root.appWindow.currentPresetTrack = root.selectedTrackIndex
                                root.appWindow.currentPresetLayerIndex = root.replaceActiveLayer ? root.selectedLayerIndex : -1
                                root.appWindow.currentPresetReplace = root.replaceActiveLayer && root.hasLayer
                                root.appWindow.currentPresetSoundFont = root.selectedSoundFont
                                root.appWindow.applyPresetSelection(modelData.presetIndex)
                            }
                            palette.buttonText: root.theme.textMain
                            contentItem: RowLayout {
                                spacing: 8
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
                                    font.pixelSize: 10
                                    font.family: root.theme.technicalFont
                                }
                            }
                            background: Rectangle {
                                color: root.theme.surfaceRaised
                                radius: 5
                                border.color: root.theme.line
                            }
                        }
                    }
                    Label {
                        visible: presetResults.count === 0
                        text: root.studio.soundFonts.length === 0
                              ? "Adicione um SF2/SF3 para listar presets."
                              : "Nenhum preset encontrado para o filtro."
                        color: root.theme.textMuted
                        font.pixelSize: 11
                    }
                    Label {
                        Layout.fillWidth: true
                        text: root.selectedTrackIndex >= 0
                              ? "Destino: faixa " + (root.selectedTrackIndex + 1) + ". A seleção adiciona uma nova camada à faixa."
                              : "Selecione uma faixa no Mixer antes de atribuir um preset."
                        color: root.theme.textMuted
                        wrapMode: Text.WordWrap
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
