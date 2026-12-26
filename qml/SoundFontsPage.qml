import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var appWindow
    required property var studio
    required property var theme

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        RowLayout {
            Label {
                text: "BIBLIOTECA SOUNDFONT"
                color: appWindow.textMain
                font.pixelSize: 20
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Button {
                text: "+  Adicionar SF2/SF3"
                Layout.minimumHeight: 36
                font.pixelSize: 12
                onClicked: studio.chooseSoundFont()
                palette.buttonText: appWindow.theme.textStrong
                background: Rectangle {
                    color: appWindow.theme.buttonBg
                    radius: 7
                    border.color: parent.visualFocus ? appWindow.textStrong : appWindow.theme.buttonBorder
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
        }

        Label {
            text: "Gerencie arquivos, bancos e instrumentos disponíveis no estúdio."
            color: appWindow.textMuted
            font.pixelSize: 13
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 18

            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    Label {
                        text: "SoundFonts instalados"
                        color: appWindow.textMain
                        font.pixelSize: 15
                        font.bold: true
                    }

                    TextField {
                        id: fontSearch
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        placeholderText: "Buscar SoundFont..."
                        color: appWindow.textMain
                        placeholderTextColor: appWindow.textMuted
                        font.pixelSize: 12
                        background: Rectangle {
                            color: appWindow.theme.surfaceDeep
                            radius: 6
                            border.color: fontSearch.activeFocus ? appWindow.accent : appWindow.line
                            border.width: fontSearch.activeFocus ? 2 : 1
                        }
                    }

                    Label {
                        text: studio.soundFonts.length === 0
                              ? "Arraste arquivos .sf2 ou .sf3 para esta área, ou use Adicionar SF2/SF3."
                              : "Carregados nesta sessão"
                        color: studio.soundFonts.length === 0 ? appWindow.accent : appWindow.textMuted
                        font.pixelSize: 12
                        Layout.fillWidth: true
                        Layout.preferredHeight: studio.soundFonts.length === 0 ? 52 : 20
                        wrapMode: Text.WordWrap
                    }

                    ListView {
                        id: soundFontList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        focus: true
                        activeFocusOnTab: true
                        keyNavigationEnabled: true
                        model: studio.soundFonts.filter(function(font) {
                            return font.toLowerCase().indexOf(fontSearch.text.toLowerCase()) !== -1
                        })
                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                            width: 10
                            contentItem: Rectangle {
                                radius: 5
                                color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                            }
                        }
                        Keys.onReturnPressed: {
                            if (currentIndex >= 0 && currentIndex < count) {
                                const fontName = currentItem ? currentItem.modelData : ""
                                studio.activateSoundFont(fontName)
                                appWindow.currentPresetSoundFont = fontName
                            }
                        }
                        Keys.onEnterPressed: {
                            if (currentIndex >= 0 && currentIndex < count) {
                                const fontName = currentItem ? currentItem.modelData : ""
                                studio.activateSoundFont(fontName)
                                appWindow.currentPresetSoundFont = fontName
                            }
                        }

                        delegate: Button {
                            required property string modelData
                            required property int index
                            width: Math.max(0, ListView.view.width - 14)
                            height: 48
                            onClicked: {
                                studio.activateSoundFont(modelData)
                                appWindow.currentPresetSoundFont = modelData
                            }
                            palette.buttonText: appWindow.textMain
                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 16
                                Label {
                                    text: modelData
                                    color: appWindow.textMain
                                    font.pixelSize: 12
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: studio.activeSoundFont === modelData ? "ATIVO" : "ATIVAR"
                                    color: studio.activeSoundFont === modelData
                                           ? appWindow.theme.background : appWindow.accent
                                    font.pixelSize: 10
                                    font.bold: true
                                    padding: 5
                                    background: Rectangle {
                                        radius: 4
                                        color: studio.activeSoundFont === modelData
                                               ? appWindow.accent : "transparent"
                                        border.color: appWindow.accent
                                        border.width: 1
                                    }
                                }
                            }
                            background: Rectangle {
                                radius: 6
                                color: studio.activeSoundFont === modelData
                                       ? appWindow.theme.surfaceSelected : "transparent"
                                border.color: parent.visualFocus ? appWindow.accent :
                                              (studio.activeSoundFont === modelData
                                               ? appWindow.accent : "transparent")
                                border.width: parent.visualFocus ? 2 : 1
                            }
                        }
                    }
                }
            }

            Frame {
                Layout.preferredWidth: 350
                Layout.minimumWidth: 300
                Layout.fillHeight: true
                background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8

                    RowLayout {
                        Layout.fillWidth: true
                        Label {
                            text: "PRESETS"
                            color: appWindow.textMain
                            font.pixelSize: 15
                            font.bold: true
                        }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: "FAIXA " + (appWindow.currentPresetTrack + 1)
                            color: appWindow.accent
                            font.pixelSize: 11
                            font.bold: true
                            font.family: appWindow.theme.technicalFont
                        }
                    }

                    Label {
                        text: appWindow.currentPresetSoundFont.length
                              ? appWindow.currentPresetSoundFont
                              : (studio.activeSoundFont.length
                                 ? studio.activeSoundFont : "Nenhum SoundFont ativo")
                        color: appWindow.textMuted
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    ComboBox {
                        id: presetTargetTrack
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        model: studio.tracks.map(function(track) { return track.name })
                        currentIndex: Math.max(0, Math.min(appWindow.currentPresetTrack, studio.tracks.length - 1))
                        font.pixelSize: 12
                        onActivated: appWindow.currentPresetTrack = currentIndex
                        palette.buttonText: appWindow.textMain
                        background: Rectangle {
                            color: appWindow.theme.surfaceDeep
                            radius: 5
                            border.color: presetTargetTrack.visualFocus ? appWindow.accent : appWindow.line
                            border.width: presetTargetTrack.visualFocus ? 2 : 1
                        }
                    }

                    TextField {
                        id: presetSearch
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        placeholderText: "Filtrar presets..."
                        color: appWindow.textMain
                        placeholderTextColor: appWindow.textMuted
                        font.pixelSize: 12
                        background: Rectangle {
                            color: appWindow.theme.surfaceDeep
                            radius: 6
                            border.color: presetSearch.activeFocus ? appWindow.accent : appWindow.line
                            border.width: presetSearch.activeFocus ? 2 : 1
                        }
                    }

                    ListView {
                        id: presetsList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        focus: true
                        activeFocusOnTab: true
                        keyNavigationEnabled: true
                        model: studio.presetsForSoundFont(appWindow.currentPresetSoundFont.length
                                                          ? appWindow.currentPresetSoundFont
                                                          : studio.activeSoundFont).map(function(preset, originalIndex) {
                            const match = preset.match(/^(.*) · Banco (\d+) · Programa (\d+)$/)
                            return {
                                name: match ? match[1] : preset,
                                bank: match ? match[2] : "",
                                program: match ? match[3] : "",
                                presetIndex: originalIndex
                            }
                        }).filter(function(item) {
                            const query = presetSearch.text.trim().toLowerCase()
                            return query.length === 0 ||
                                   item.name.toLowerCase().indexOf(query) !== -1 ||
                                   String(item.bank).indexOf(query) !== -1 ||
                                   String(item.program).indexOf(query) !== -1
                        })
                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                            width: 10
                            contentItem: Rectangle {
                                radius: 5
                                color: parent.pressed ? appWindow.accent : appWindow.theme.lineSoft
                            }
                        }
                        Keys.onReturnPressed: {
                            if (currentIndex >= 0 && currentIndex < count) {
                                const item = currentItem ? currentItem.modelData : null
                                if (!item) return
                                studio.selectPreset(appWindow.currentPresetTrack,
                                    appWindow.currentPresetSoundFont.length ? appWindow.currentPresetSoundFont : studio.activeSoundFont,
                                    item.presetIndex)
                            }
                        }
                        Keys.onEnterPressed: {
                            if (currentIndex >= 0 && currentIndex < count) {
                                const item = currentItem ? currentItem.modelData : null
                                if (!item) return
                                studio.selectPreset(appWindow.currentPresetTrack,
                                    appWindow.currentPresetSoundFont.length ? appWindow.currentPresetSoundFont : studio.activeSoundFont,
                                    item.presetIndex)
                            }
                        }

                        delegate: Button {
                            required property var modelData
                            required property int index
                            width: Math.max(0, ListView.view.width - 14)
                            height: 38
                            font.pixelSize: 12
                            onClicked: studio.selectPreset(
                                appWindow.currentPresetTrack,
                                appWindow.currentPresetSoundFont.length
                                    ? appWindow.currentPresetSoundFont
                                    : studio.activeSoundFont,
                                modelData.presetIndex
                            )
                            palette.buttonText: appWindow.textMain
                            contentItem: RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 18
                                spacing: 6
                                Label {
                                    text: modelData.name
                                    color: appWindow.textMain
                                    font.pixelSize: 12
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: "B:" + modelData.bank + " P:" + modelData.program
                                    color: appWindow.theme.sectionHeader
                                    font.pixelSize: 10
                                    font.family: appWindow.theme.technicalFont
                                    padding: 4
                                    background: Rectangle {
                                        color: appWindow.theme.surfaceDeep
                                        radius: 4
                                        border.color: appWindow.line
                                    }
                                }
                            }
                            background: Rectangle {
                                color: parent.down ? appWindow.theme.accentSoft : appWindow.panelRaised
                                radius: 5
                                border.color: parent.visualFocus ? appWindow.accent : appWindow.line
                                border.width: parent.visualFocus ? 2 : 1
                            }
                        }
                    }
                    Label {
                        visible: presetsList.count === 0
                        Layout.fillWidth: true
                        text: studio.soundFonts.length === 0
                              ? "Carregue um SoundFont para listar instrumentos."
                              : "Nenhum preset corresponde ao filtro."
                        color: appWindow.textMuted
                        font.pixelSize: 12
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
        }
    }
}
