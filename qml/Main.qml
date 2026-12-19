import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1180
    height: 760
    minimumWidth: 900
    minimumHeight: 620
    visible: true
    title: "FluidSynth Studio Linux"
    color: "#111318"

    header: ToolBar {
        background: Rectangle { color: "#191d25" }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18
            Label {
                text: "FLUIDSYNTH STUDIO"
                color: "#e7eaf0"
                font.pixelSize: 17
                font.bold: true
            }
            Label {
                text: "LINUX"
                color: "#8d9bb2"
                font.pixelSize: 11
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "Motor não iniciado"
                color: "#c6a66b"
                font.pixelSize: 12
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 16

        Frame {
            Layout.preferredWidth: 205
            Layout.fillHeight: true
            background: Rectangle {
                color: "#191d25"
                radius: 10
                border.color: "#2a303b"
            }
            ColumnLayout {
                anchors.fill: parent
                Label { text: "ESTÚDIO"; color: "#8290a6"; font.pixelSize: 11; font.bold: true }
                Repeater {
                    model: ["Mixer MIDI", "SoundFonts", "Efeitos", "Edição de timbre", "Áudio e MIDI", "Configurações"]
                    delegate: Button {
                        Layout.fillWidth: true
                        text: modelData
                        display: AbstractButton.TextOnly
                        contentItem: Label {
                            text: parent.text
                            color: "#e1e6ef"
                            verticalAlignment: Text.AlignVCenter
                            leftPadding: 8
                        }
                        background: Rectangle {
                            color: "transparent"
                            radius: 6
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Label {
                    text: "Versão 0.1.0 · Em desenvolvimento"
                    color: "#748096"
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            background: Rectangle {
                color: "#191d25"
                radius: 10
                border.color: "#2a303b"
            }
            ColumnLayout {
                anchors.fill: parent
                spacing: 12
                Label {
                    text: "Bem-vindo ao FluidSynth Studio"
                    color: "#edf0f6"
                    font.pixelSize: 25
                    font.bold: true
                }
                Label {
                    text: "Seu ambiente de síntese SoundFont para Linux."
                    color: "#a8b2c2"
                    font.pixelSize: 14
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#303744"
                }
                Label {
                    text: "Preparação do ambiente"
                    color: "#e1e6ef"
                    font.pixelSize: 16
                    font.bold: true
                }
                Label {
                    Layout.fillWidth: true
                    text: "A interface inicial está criada. A próxima etapa é verificar as versões e os dispositivos disponíveis no sistema antes de conectar o motor de áudio."
                    color: "#a8b2c2"
                    wrapMode: Text.WordWrap
                }
                Item { Layout.fillHeight: true }
                Label {
                    text: "Nenhuma configuração de áudio ou MIDI foi alterada."
                    color: "#c6a66b"
                    font.pixelSize: 12
                }
            }
        }
    }
}
