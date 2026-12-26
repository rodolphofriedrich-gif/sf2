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
                        Label { text: "PROCESSAMENTO DE ÁUDIO"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
                        Label { text: "Controles de efeitos com o mesmo padrão de potenciômetros do mixer."; color: appWindow.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#303438" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 12
                            columnSpacing: 12
                            Repeater {
                                model: ["REVERB", "CHORUS", "DELAY", "COMPRESSOR"]
                                delegate: Frame {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 245
                                    background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        RowLayout {
                                            Label { text: modelData; color: appWindow.textMain; font.pixelSize: 13; font.bold: true }
                                            Item { Layout.fillWidth: true }
                                            Switch {
                                                checked: modelData === "REVERB" ? studio.reverbEnabled :
                                                         modelData === "CHORUS" ? studio.chorusEnabled : false
                                                enabled: modelData === "REVERB" || modelData === "CHORUS"
                                                onToggled: {
                                                    if (modelData === "REVERB")
                                                        studio.setEffects(checked, studio.chorusEnabled)
                                                    else if (modelData === "CHORUS")
                                                        studio.setEffects(studio.reverbEnabled, checked)
                                                }
                                            }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 18
                                            Repeater {
                                                model: modelData === "REVERB" ? ["Room", "Damping", "Width", "Level"] :
                                                       modelData === "CHORUS" ? ["Voices", "Level", "Speed", "Depth"] :
                                                       modelData === "DELAY" ? ["Time", "Feedback", "Mix"] : ["Threshold", "Ratio", "Attack"]
                                                delegate: StudioKnob {
                                                    required property string modelData
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    caption: modelData
                                                    value: 50
                                                    enabled: false
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Label { text: "Os parâmetros serão habilitados após a integração com o FluidSynth."; color: "#D6A34A"; font.pixelSize: 10 }
                    }
                }
