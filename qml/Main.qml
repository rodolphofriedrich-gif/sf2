import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: 1280
    height: 820
    minimumWidth: 980
    minimumHeight: 680
    visible: true
    title: "FluidSynth Studio Linux"
    color: "#10131a"

    property string page: "Mixer MIDI"
    property int selectedChannel: 0

    header: ToolBar {
        background: Rectangle {
            color: "#191e28"
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 18
            anchors.rightMargin: 18

            Label {
                text: "FLUIDSYNTH STUDIO"
                color: "#f0f3f8"
                font.pixelSize: 17
                font.bold: true
            }

            Label {
                text: "LINUX"
                color: "#8797b1"
                font.pixelSize: 11
            }

            Item {
                Layout.fillWidth: true
            }

            Label {
                text: studio.status
                color: studio.engineRunning ? "#80c9a0" : "#d5ae70"
                font.pixelSize: 12
            }

            Button {
                text: studio.engineRunning ? "Desligar motor" : "Iniciar motor"
                onClicked: studio.engineRunning ? studio.stopEngine() : studio.startEngine()
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        Frame {
            Layout.preferredWidth: 205
            Layout.fillHeight: true

            background: Rectangle {
                color: "#191e28"
                radius: 10
                border.color: "#2b3443"
            }

            ColumnLayout {
                anchors.fill: parent

                Label {
                    text: "ESTÚDIO"
                    color: "#8493aa"
                    font.bold: true
                    font.pixelSize: 11
                }

                Repeater {
                    model: ["Mixer MIDI", "SoundFonts", "Efeitos", "Cenas", "Áudio e MIDI", "Configurações"]

                    delegate: Button {
                        Layout.fillWidth: true
                        text: modelData
                        highlighted: win.page === modelData
                        onClicked: win.page = modelData
                    }
                }

                Item {
                    Layout.fillHeight: true
                }

                Label {
                    text: "v0.2.0 · Em desenvolvimento"
                    color: "#7d8ba1"
                    font.pixelSize: 10
                }
            }
        }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true

            background: Rectangle {
                color: "#191e28"
                radius: 10
                border.color: "#2b3443"
            }

            StackLayout {
                anchors.fill: parent
                currentIndex: ["Mixer MIDI", "SoundFonts", "Efeitos", "Cenas", "Áudio e MIDI", "Configurações"].indexOf(win.page)

                ScrollView {
                    ColumnLayout {
                        width: parent.width
                        spacing: 12

                        Label {
                            text: "Mixer MIDI · 16 canais"
                            color: "#eef2f8"
                            font.pixelSize: 24
                            font.bold: true
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2

                            Repeater {
                                model: 16

                                delegate: Frame {
                                    Layout.fillWidth: true

                                    background: Rectangle {
                                        color: "#222a37"
                                        radius: 8
                                    }

                                    ColumnLayout {
                                        anchors.fill: parent

                                        RowLayout {
                                            Label {
                                                text: "CANAL " + (index + 1)
                                                color: "#dfe6f0"
                                                font.bold: true
                                            }

                                            Item {
                                                Layout.fillWidth: true
                                            }

                                            CheckBox {
                                                text: "Mute"
                                                onToggled: studio.setChannelMute(index, checked)
                                            }

                                            CheckBox {
                                                text: "Solo"
                                                onToggled: studio.setChannelSolo(index, checked)
                                            }
                                        }

                                        Slider {
                                            Layout.fillWidth: true
                                            from: 0
                                            to: 1
                                            value: 0.8
                                            onMoved: studio.setChannelVolume(index, value)
                                        }

                                        Label {
                                            text: "Volume por controlador MIDI CC7"
                                            color: "#8998ae"
                                            font.pixelSize: 10
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                ColumnLayout {
                    spacing: 12

                    Label {
                        text: "Biblioteca SoundFont"
                        color: "#eef2f8"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    RowLayout {
                        Button {
                            text: "Adicionar SF2 / SF3"
                            onClicked: studio.chooseSoundFont()
                        }

                        Label {
                            text: studio.activeSoundFont
                            color: "#a9b6c9"
                            Layout.fillWidth: true
                            elide: Text.ElideMiddle
                        }
                    }

                    Label {
                        text: "SoundFonts carregados"
                        color: "#dfe6f0"
                        font.bold: true
                    }

                    Repeater {
                        model: studio.soundFonts

                        delegate: Label {
                            text: "• " + modelData
                            color: "#9eabc0"
                        }
                    }

                    Label {
                        text: "Presets disponíveis"
                        color: "#dfe6f0"
                        font.bold: true
                    }

                    RowLayout {
                        Label {
                            text: "Canal de destino"
                            color: "#a9b6c9"
                        }

                        ComboBox {
                            model: Array.from({ length: 16 }, (_, i) => "Canal " + (i + 1))
                            onActivated: win.selectedChannel = currentIndex
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: studio.presets

                        delegate: ItemDelegate {
                            width: ListView.view.width
                            text: modelData
                            onClicked: studio.selectPreset(win.selectedChannel, index)
                        }
                    }
                }

                ColumnLayout {
                    spacing: 18

                    Label {
                        text: "Efeitos"
                        color: "#eef2f8"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    CheckBox {
                        text: "Reverb"
                        checked: studio.reverbEnabled
                        onToggled: studio.setEffects(checked, studio.chorusEnabled)
                    }

                    CheckBox {
                        text: "Chorus"
                        checked: studio.chorusEnabled
                        onToggled: studio.setEffects(studio.reverbEnabled, checked)
                    }

                    Label {
                        text: "Aplicados à instância independente do aplicativo."
                        color: "#8998ae"
                    }
                }

                ColumnLayout {
                    spacing: 12

                    Label {
                        text: "Cenas"
                        color: "#eef2f8"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    RowLayout {
                        TextField {
                            id: sceneName
                            placeholderText: "Nome da cena"
                            Layout.fillWidth: true
                        }

                        Button {
                            text: "Salvar cena"
                            onClicked: {
                                studio.saveScene(sceneName.text)
                                sceneName.clear()
                            }
                        }
                    }

                    ListView {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        model: studio.scenes
                        clip: true

                        delegate: RowLayout {
                            width: ListView.view.width

                            Label {
                                text: modelData
                                color: "#dfe6f0"
                                Layout.fillWidth: true
                            }

                            Button {
                                text: "Carregar"
                                onClicked: studio.loadScene(modelData)
                            }

                            Button {
                                text: "Excluir"
                                onClicked: studio.deleteScene(modelData)
                            }
                        }
                    }

                    Label {
                        text: "As cenas salvam volumes, mute/solo e efeitos. SoundFonts e presets ainda não são restaurados automaticamente."
                        color: "#8998ae"
                        wrapMode: Text.WordWrap
                    }
                }

                ColumnLayout {
                    spacing: 12

                    Label {
                        text: "Áudio e MIDI"
                        color: "#eef2f8"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    Label {
                        text: "Saída: backend padrão disponível no FluidSynth."
                        color: "#dfe6f0"
                    }

                    Label {
                        text: "A aplicação abre sua própria saída. Não altera PipeWire, PulseAudio, ALSA ou outros programas."
                        color: "#9eabc0"
                        wrapMode: Text.WordWrap
                    }

                    Label {
                        text: "Entradas MIDI"
                        color: "#dfe6f0"
                        font.bold: true
                    }

                    Repeater {
                        model: studio.midiInputs()

                        delegate: Label {
                            text: modelData
                            color: "#d5ae70"
                        }
                    }
                }

                ColumnLayout {
                    spacing: 12

                    Label {
                        text: "Configurações"
                        color: "#eef2f8"
                        font.pixelSize: 24
                        font.bold: true
                    }

                    Label {
                        text: "FluidSynth do sistema · 44.100 Hz · Polifonia 256"
                        color: "#dfe6f0"
                    }

                    Label {
                        text: "Preferências e estado das cenas ficam isolados na pasta de dados do aplicativo."
                        color: "#80c9a0"
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
}
