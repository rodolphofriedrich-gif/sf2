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
    readonly property string moduleId: "Configurações do Estúdio"
    signal moduleChangeRequested(string moduleId)
    signal selectLayerRequested(int index)

    visible: activeModule === moduleId
    implicitHeight: section.implicitHeight

    InspectorSection {
                id: section
                        width: root.width
                        theme: root.theme
                        visible: root.activeModule === "Configurações do Estúdio"
                        title: "CONFIGURAÇÕES DO ESTÚDIO"
                        moduleId: "Configurações do Estúdio"
                        activeModule: root.activeModule
                        summary: "Versão 0.4.0"
    
                        ColumnLayout {
                            Layout.fillWidth: true
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "Tema"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                                Label { text: "Grafite / Roxo"; color: root.theme.textMain; font.pixelSize: 11 }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "Idioma"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                                Label { text: "Português (Brasil)"; color: root.theme.textMain; font.pixelSize: 11 }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Label { text: "Versão"; color: root.theme.textMuted; font.pixelSize: 11; Layout.fillWidth: true }
                                Label { text: "0.4.0"; color: root.theme.textMain; font.pixelSize: 11; font.family: root.theme.technicalFont }
                            }
                            Button {
                                text: "Sobre o FluidSynth Studio Linux"
                                Layout.fillWidth: true
                                font.pixelSize: 11
                                onClicked: appWindow.openAboutDialog()
                            }
                            Label {
                                text: "A instância FluidSynth do aplicativo é independente e não altera a biblioteca do sistema, Qsynth ou REAPER. Preferências avançadas e seleção de idioma ainda não estão disponíveis."
                                color: root.theme.textMuted
                                font.pixelSize: 11
                                wrapMode: Text.WordWrap
                                Layout.fillWidth: true
                            }
                        }
                    }
}
