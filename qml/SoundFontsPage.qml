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
            Label { text: "BIBLIOTECA SOUNDFONT"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
            Item { Layout.fillWidth: true }
            Button {
                text: "+  Adicionar SF2/SF3"
                onClicked: studio.chooseSoundFont()
                palette.buttonText: appWindow.theme.textStrong
                background: Rectangle { color: appWindow.theme.buttonBg; radius: 7; border.color: appWindow.theme.buttonBorder }
            }
        }

        Label {
            text: "Gerencie arquivos, bancos e instrumentos disponíveis no estúdio."
            color: appWindow.textMuted
            font.pixelSize: 12
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // ---- Lista de SoundFonts ----
            Frame {
                Layout.fillWidth: true
                Layout.fillHeight: true
                background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

                ColumnLayout {
                    anchors.fill: parent

                    Label { text: "SoundFonts instalados"; color: appWindow.textMain; font.pixelSize: 14; font.bold: true }

                    TextField {
                        id: fontSearch
                        Layout.fillWidth: true
                        placeholderText: "Buscar SoundFont..."
                        color: appWindow.textMain
                        placeholderTextColor: appWindow.textMuted
                        background: Rectangle { color: appWindow.theme.surfaceDeep; radius: 6; border.color: appWindow.line }
                    }

                    Label {
                        text: studio.soundFonts.length === 0
                              ? "Nenhum SoundFont carregado. Use Adicionar SF2/SF3 para carregar um arquivo."
                              : "Carregados nesta sessão"
                        color: appWindow.textMuted
                        font.pixelSize: 10
                        Layout.fillWidth: true
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: studio.soundFonts.filter(function(font) {
                            return font.toLowerCase().indexOf(fontSearch.text.toLowerCase()) !== -1
                        })

                        delegate: Rectangle {
                            required property string modelData
                            required property int index
                            width: ListView.view.width
                            height: 42
                            radius: 6
                            color: studio.activeSoundFont === modelData ? appWindow.theme.surfaceSelected : "transparent"
                            border.color: studio.activeSoundFont === modelData ? appWindow.accent : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8

                                Label {
                                    text: modelData
                                    color: appWindow.textMain
                                    elide: Text.ElideMiddle
                                    Layout.fillWidth: true
                                }
                                Label {
                                    text: studio.activeSoundFont === modelData ? "ATIVO" : "ATIVAR"
                                    color: appWindow.accent
                                    font.pixelSize: 9
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                onClicked: {
                                    studio.activateSoundFont(modelData)
                                    appWindow.currentPresetSoundFont = modelData
                                }
                            }
                        }
                    }
                }
            }

            // ---- Painel de presets ----
            Frame {
                Layout.preferredWidth: 310
                Layout.fillHeight: true
                background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

                ColumnLayout {
                    anchors.fill: parent

                    Label { text: "PRESETS"; color: appWindow.textMain; font.pixelSize: 14; font.bold: true }

                    Label {
                        text: appWindow.currentPresetSoundFont.length
                              ? appWindow.currentPresetSoundFont
                              : (studio.activeSoundFont.length ? studio.activeSoundFont : "Nenhum SoundFont ativo")
                        color: appWindow.textMuted
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }

                    ComboBox {
                        id: presetTargetTrack
                        Layout.fillWidth: true
                        model: studio.tracks.map(function(track) { return track.name })
                        currentIndex: Math.max(0, Math.min(appWindow.currentPresetTrack, studio.tracks.length - 1))
                        onActivated: appWindow.currentPresetTrack = currentIndex
                    }

                    TextField {
                        id: presetSearch
                        Layout.fillWidth: true
                        placeholderText: "Filtrar presets..."
                        color: appWindow.textMain
                        placeholderTextColor: appWindow.textMuted
                        background: Rectangle { color: appWindow.theme.surfaceDeep; radius: 6; border.color: appWindow.line }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: studio.presetsForSoundFont(appWindow.currentPresetSoundFont.length
                                                          ? appWindow.currentPresetSoundFont
                                                          : studio.activeSoundFont).map(function(preset, originalIndex) {
                            return { name: preset, presetIndex: originalIndex }
                        }).filter(function(preset) {
                            return preset.name.toLowerCase().indexOf(presetSearch.text.toLowerCase()) !== -1
                        })

                        delegate: Button {
                            required property var modelData
                            width: ListView.view.width
                            text: modelData.name
                            font.pixelSize: 10
                            contentItem: Text {
                                text: parent.text
                                font: parent.font
                                color: parent.palette.buttonText
                                horizontalAlignment: Text.AlignLeft
                                verticalAlignment: Text.AlignVCenter
                                elide: Text.ElideRight
                            }
                            onClicked: {
                                studio.selectPreset(
                                    appWindow.currentPresetTrack,
                                    appWindow.currentPresetSoundFont.length
                                        ? appWindow.currentPresetSoundFont
                                        : studio.activeSoundFont,
                                    modelData.presetIndex
                                )
                            }
                            palette.buttonText: appWindow.textMain
                            background: Rectangle {
                                color: parent.down ? appWindow.theme.accentSoft : appWindow.panelRaised
                                radius: 5
                                border.color: appWindow.line
                            }
                        }
                    }

                    Label {
                        text: "Faixa de destino: " + (appWindow.currentPresetTrack + 1)
                        color: appWindow.accent
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
