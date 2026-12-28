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
    readonly property string moduleId: "Cenas / Snapshots"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    InspectorSection {
                id: section
                        width: root.width
                        theme: root.theme
                        visible: root.activeModule === "Cenas / Snapshots"
                        title: "CENAS / SNAPSHOTS"
                        moduleId: "Cenas / Snapshots"
                        activeModule: root.activeModule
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
}
