import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

{
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Label { text: "CONFIGURAÇÕES"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                        Label { text: "Preferências gerais e comportamento do FluidSynth Studio."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#303438" }
                        Frame {
                            Layout.fillWidth: true
                            background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                            ColumnLayout {
                                anchors.fill: parent
                                Label { text: "INTERFACE"; color: "#D8C69F"; font.pixelSize: 11; font.bold: true }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "Tema visual"; color: window.textMain; Layout.fillWidth: true }
                                    Label { text: "Azul escuro • padrão de estúdio"; color: window.textMuted }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "Idioma"; color: window.textMain; Layout.fillWidth: true }
                                    Label { text: "Português (Brasil)"; color: window.textMuted }
                                }
                            }
                        }
                        Frame {
                            Layout.fillWidth: true
                            background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                            ColumnLayout {
                                anchors.fill: parent
                                Label { text: "MOTOR FLUIDSYNTH"; color: "#D8C69F"; font.pixelSize: 11; font.bold: true }
                                Label {
                                    text: "A integração utilizará a biblioteca instalada no sistema. O aplicativo manterá suas configurações isoladas e não substituirá o FluidSynth, Qsynth ou REAPER."
                                    color: window.textMuted
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Label { text: "As preferências serão persistidas localmente quando a camada de configurações estiver implementada."; color: "#D6A34A"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                    }
                }
