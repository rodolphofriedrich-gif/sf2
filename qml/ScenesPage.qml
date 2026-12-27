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
                text: "Importar JSON"
                onClicked: studio.importScene()
                palette.buttonText: appWindow.textMain
                Layout.minimumHeight: 34
                font.pixelSize: 11
                background: Rectangle { color: appWindow.theme.surfaceRaised; radius: 7; border.color: parent.visualFocus ? appWindow.accent : appWindow.line; border.width: parent.visualFocus ? 2 : 1 }
            }
            Button {
                text: "+ Nova cena"
                enabled: studio.engineRunning
                onClicked: appWindow.openNewSceneDialog()
                palette.buttonText: appWindow.theme.textStrong
                Layout.minimumHeight: 34
                font.pixelSize: 11
                background: Rectangle { color: appWindow.theme.buttonBg; radius: 7; border.color: parent.visualFocus ? appWindow.textStrong : appWindow.theme.buttonBorder; border.width: parent.visualFocus ? 2 : 1 }
            }
        }

        Label {
            text: "Salve e recupere configurações completas do estúdio, seguindo o conceito de cenas do bs-16i."
            color: appWindow.textMuted
            font.pixelSize: 12
        }

        Label {
            visible: !studio.engineRunning
            text: "Ligue o motor para salvar uma cena. Ao carregar uma cena, o motor será iniciado automaticamente."
            color: appWindow.accent
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 3

            Repeater {
                model: appWindow.sceneNames
                delegate: Frame {
                    required property string modelData
                    Layout.fillWidth: true
                    Layout.preferredHeight: 225
                    background: Rectangle {
                        color: appWindow.selectedScene === modelData ? appWindow.theme.surfaceSelected : appWindow.panel
                        radius: 9
                        border.color: appWindow.selectedScene === modelData ? appWindow.accent : appWindow.line
                    }

                    ColumnLayout {
                        anchors.fill: parent
                        Label { text: "▣"; color: appWindow.accent; font.pixelSize: 24 }
                        Label { text: modelData; color: appWindow.textMain; font.pixelSize: 15; font.bold: true }
                        Label { text: "Cena salva • " + modelData; color: appWindow.textMuted; font.pixelSize: 11 }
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
                                palette.buttonText: appWindow.theme.textStrong
                                background: Rectangle { color: appWindow.theme.buttonBg; radius: 6; border.color: appWindow.theme.buttonBorder }
                            }
                            Button {
                                text: "Excluir"
                                onClicked: {
                                    appWindow.sceneToDelete = modelData
                                    appWindow.openDeleteSceneDialog()
                                }
                                palette.buttonText: appWindow.theme.dangerText
                                background: Rectangle { color: appWindow.theme.dangerBg; radius: 6; border.color: appWindow.theme.dangerBorder }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Button {
                                text: "Renomear"
                                Layout.fillWidth: true
                                onClicked: {
                                    appWindow.sceneToRename = modelData
                                    appWindow.openRenameSceneDialog()
                                }
                                palette.buttonText: appWindow.textMain
                                background: Rectangle { color: appWindow.theme.surfaceRaised; radius: 6; border.color: appWindow.line }
                            }
                            Button {
                                text: "Duplicar"
                                Layout.fillWidth: true
                                onClicked: {
                                    appWindow.sceneToDuplicate = modelData
                                    appWindow.openDuplicateSceneDialog()
                                }
                                palette.buttonText: appWindow.textMain
                                background: Rectangle { color: appWindow.theme.surfaceRaised; radius: 6; border.color: appWindow.line }
                            }
                            Button {
                                text: "Exportar"
                                Layout.fillWidth: true
                                onClicked: studio.exportScene(modelData)
                                palette.buttonText: appWindow.textMain
                                background: Rectangle { color: appWindow.theme.surfaceRaised; radius: 6; border.color: appWindow.line }
                            }
                        }
                    }
                }
            }
        }

        Label {
            text: "As cenas armazenam faixas, canais MIDI de entrada, camadas independentes, zonas de teclas, mixagem, mute/solo e sends. SoundFonts precisam estar disponíveis para restaurar os instrumentos."
            color: appWindow.accent
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
