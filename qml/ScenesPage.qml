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
                            Label { text: "CENAS"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "+ Nova cena"
                                onClicked: appWindow.openNewSceneDialog()
                                palette.buttonText: "#ffffff"
                                background: Rectangle { color: "#51442D"; radius: 7; border.color: "#C6A15B" }
                            }
                        }
                        Label { text: "Salve e recupere configurações completas do estúdio, seguindo o conceito de cenas do bs-16i."; color: appWindow.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#303438" }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 3
                            Repeater {
                                model: appWindow.sceneNames
                                delegate: Frame {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 190
                                    background: Rectangle {
                                        color: appWindow.selectedScene === modelData ? "#302C25" : appWindow.panel
                                        radius: 9
                                        border.color: appWindow.selectedScene === modelData ? "#D6A34A" : appWindow.line
                                    }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        Label { text: "▣"; color: "#D6A34A"; font.pixelSize: 24 }
                                        Label { text: modelData; color: appWindow.textMain; font.pixelSize: 15; font.bold: true }
                                        Label { text: "Cena salva • " + modelData; color: appWindow.textMuted; font.pixelSize: 10 }
                                        Item { Layout.fillHeight: true }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Button {
                                                text: appWindow.selectedScene === modelData ? "✓ Ativa" : "Carregar"
                                                Layout.fillWidth: true
                                                onClicked: {
                                                    if (studio.loadScene(modelData))
                                                        appWindow.selectedScene = modelData
                                                }
                                                palette.buttonText: "#ffffff"
                                                background: Rectangle { color: "#51442D"; radius: 6; border.color: "#C6A15B" }
                                            }
                                            Button {
                                                text: "Excluir"
                                                onClicked: {
                                                    appWindow.sceneToDelete = modelData
                                                    appWindow.openDeleteSceneDialog()
                                                }
                                                palette.buttonText: "#f2c4ce"
                                                background: Rectangle { color: "#48263d"; radius: 6; border.color: "#8b3d54" }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Label { text: "Persistência local: camadas, presets, volume, panorama, mute, solo, Reverb e Chorus. SoundFonts precisam estar carregados para restaurar as camadas."; color: "#D6A34A"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                    }
                }
