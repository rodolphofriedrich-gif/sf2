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
    readonly property string moduleId: "Áudio, MIDI & Roteamento"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    InspectorSection {
                id: section
                        width: root.width
                        theme: root.theme
                        visible: root.activeModule === "Áudio, MIDI & Roteamento"
                        title: "ÁUDIO, MIDI & ROTEAMENTO"
                        moduleId: "Áudio, MIDI & Roteamento"
                        activeModule: root.activeModule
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
                                Button {
                                    text: "↺ Resetar rotas"
                                    font.pixelSize: 10
                                    enabled: studio.midiDevices.length > 0
                                    onClicked: studio.resetMidiRouting()
                                    ToolTip.visible: hovered
                                    ToolTip.text: "Remover canais forçados; dispositivos passam a seguir o canal MIDI recebido"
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
}
