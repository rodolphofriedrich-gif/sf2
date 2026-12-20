import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1280
    height: 800
    minimumWidth: 1024
    minimumHeight: 680
    visible: true
    title: "FluidSynth Studio Linux"
    color: "#080d35"

    property int currentBank: 0

    header: ToolBar {
        implicitHeight: 72
        background: Rectangle { color: "#080d35" }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 12

            Button {
                text: "FLUIDSYNTH STUDIO"
                font.pixelSize: 16
                font.bold: true
                palette.buttonText: "#f2f4ff"
                background: Rectangle { color: "#111947"; radius: 8; border.color: "#66749a" }
            }
            Label { text: "LINUX"; color: "#8998c2"; font.pixelSize: 10; font.bold: true }
            Item { Layout.fillWidth: true }
            Button {
                text: "▶"
                font.pixelSize: 18
                Layout.preferredWidth: 48
                background: Rectangle { color: "#111947"; radius: 8; border.color: "#68769c" }
                palette.buttonText: "#ffffff"
            }
            Button {
                text: "■"
                font.pixelSize: 16
                Layout.preferredWidth: 48
                background: Rectangle { color: "#111947"; radius: 8; border.color: "#68769c" }
                palette.buttonText: "#ffffff"
            }
            Label {
                text: "001 | 1 | 000     4/4     120 BPM"
                color: "#e4e9ff"
                font.pixelSize: 13
                padding: 12
                background: Rectangle { color: "#101743"; radius: 8; border.color: "#68769c" }
            }
            Item { Layout.fillWidth: true }
            Label { text: "MIDI  •  DESKTOP"; color: "#aeb9df"; font.pixelSize: 11 }
            Button {
                text: "⚙"
                font.pixelSize: 20
                Layout.preferredWidth: 48
                background: Rectangle { color: "#111947"; radius: 8; border.color: "#68769c" }
                palette.buttonText: "#ffffff"
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 14

        Frame {
            Layout.preferredWidth: 174
            Layout.fillHeight: true
            padding: 12
            background: Rectangle { color: "#101743"; radius: 12; border.color: "#35416f" }
            ColumnLayout {
                anchors.fill: parent
                spacing: 8
                Label { text: "ESTÚDIO"; color: "#8795bd"; font.pixelSize: 10; font.bold: true; Layout.bottomMargin: 8 }
                Repeater {
                    model: ["Mixer MIDI", "SoundFonts", "Efeitos", "Edição de timbre", "Áudio e MIDI", "Configurações"]
                    delegate: Button {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 42
                        text: modelData
                        font.pixelSize: 12
                        palette.buttonText: "#e5eaff"
                        background: Rectangle {
                            radius: 7
                            color: index === 0 ? "#26366e" : "transparent"
                            border.color: index === 0 ? "#7d91d2" : "transparent"
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Label {
                    text: "16 canais MIDI\nInterface em desenvolvimento"
                    color: "#7887b2"
                    font.pixelSize: 10
                    lineHeight: 1.3
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 14
            background: Rectangle { color: "#0d143f"; radius: 12; border.color: "#53618f"; border.width: 1 }

            ColumnLayout {
                anchors.fill: parent
                spacing: 10

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "MIXER MIDI"
                        color: "#f0f3ff"
                        font.pixelSize: 19
                        font.bold: true
                    }
                    Label {
                        text: "  •  16 canais"
                        color: "#91a0cb"
                        font.pixelSize: 12
                    }
                    Item { Layout.fillWidth: true }
                    Button {
                        text: "Canais 1–8"
                        checkable: true
                        checked: window.currentBank === 0
                        onClicked: window.currentBank = 0
                        palette.buttonText: checked ? "#ffffff" : "#b9c5e9"
                        background: Rectangle { radius: 7; color: parent.checked ? "#344b91" : "#111943"; border.color: "#6879ae" }
                    }
                    Button {
                        text: "Canais 9–16"
                        checkable: true
                        checked: window.currentBank === 1
                        onClicked: window.currentBank = 1
                        palette.buttonText: checked ? "#ffffff" : "#b9c5e9"
                        background: Rectangle { radius: 7; color: parent.checked ? "#344b91" : "#111943"; border.color: "#6879ae" }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: "#34416f"
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 7

                    Repeater {
                        model: 8
                        delegate: Frame {
                            id: channelStrip
                            property int channelNumber: index + window.currentBank * 8 + 1
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.minimumWidth: 70
                            Layout.preferredWidth: 92
                            padding: 6
                            background: Rectangle {
                                color: "#111943"
                                radius: 9
                                border.color: "#485783"
                            }

                            ColumnLayout {
                                anchors.fill: parent
                                spacing: 7

                                Label {
                                    text: "CH " + channelStrip.channelNumber
                                    color: "#e8edff"
                                    font.pixelSize: 12
                                    font.bold: true
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Dial {
                                    id: panDial
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 54
                                    Layout.preferredHeight: 54
                                    from: 0
                                    to: 100
                                    value: 50
                                    background: Item {
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 48
                                            height: 48
                                            radius: 24
                                            color: "#080d2b"
                                            border.color: "#aab5d2"
                                            border.width: 2
                                        }
                                        Rectangle {
                                            anchors.centerIn: parent
                                            width: 40
                                            height: 40
                                            radius: 20
                                            color: "#171f4a"
                                            border.color: "#56658e"
                                        }
                                        Rectangle {
                                            width: 3
                                            height: 13
                                            radius: 1
                                            color: "#fff5d7"
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 4
                                            rotation: panDial.angle
                                            transformOrigin: Item.Bottom
                                        }
                                    }
                                    handle: Rectangle { visible: false; width: 1; height: 1 }
                                }
                                Label {
                                    text: "L     PAN     R"
                                    color: "#8796c0"
                                    font.pixelSize: 8
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Button {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 36
                                    text: "Sem instrumento"
                                    font.pixelSize: 9
                                    palette.buttonText: "#eef1ff"
                                    background: Rectangle { color: "#1b285c"; radius: 6; border.color: "#7786b5" }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 4
                                    Button {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 27
                                        text: "M"
                                        font.pixelSize: 10
                                        checkable: true
                                        palette.buttonText: checked ? "#ffffff" : "#aebce4"
                                        background: Rectangle { radius: 5; color: parent.checked ? "#8b3d54" : "#18224e"; border.color: "#63739f" }
                                    }
                                    Button {
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 27
                                        text: "S"
                                        font.pixelSize: 10
                                        checkable: true
                                        palette.buttonText: checked ? "#ffffff" : "#aebce4"
                                        background: Rectangle { radius: 5; color: parent.checked ? "#a47a2d" : "#18224e"; border.color: "#63739f" }
                                    }
                                }

                                Label {
                                    text: "VOLUME"
                                    color: "#8796c0"
                                    font.pixelSize: 8
                                    Layout.alignment: Qt.AlignHCenter
                                }

                                Slider {
                                    id: volumeSlider
                                    Layout.fillHeight: true
                                    Layout.alignment: Qt.AlignHCenter
                                    Layout.preferredWidth: 38
                                    orientation: Qt.Vertical
                                    from: 0
                                    to: 127
                                    value: 96
                                    background: Rectangle {
                                        x: (parent.width - width) / 2
                                        y: 0
                                        width: 5
                                        height: parent.height
                                        radius: 3
                                        color: "#080d2b"
                                        border.color: "#59688f"
                                        Rectangle {
                                            anchors.bottom: parent.bottom
                                            width: parent.width
                                            height: parent.height * volumeSlider.visualPosition
                                            radius: 3
                                            color: "#d49a42"
                                        }
                                    }
                                    handle: Rectangle {
                                        x: (parent.width - width) / 2
                                        y: volumeSlider.topPadding + volumeSlider.visualPosition * (volumeSlider.availableHeight - height)
                                        width: 31
                                        height: 17
                                        radius: 4
                                        color: "#252d4c"
                                        border.color: "#d6d9e3"
                                        border.width: 1
                                        Rectangle { anchors.centerIn: parent; width: 19; height: 2; color: "#e5e0ce" }
                                        Rectangle { anchors.centerIn: parent; width: 19; height: 1; y: 4; color: "#777f9b" }
                                    }
                                }

                                Label {
                                    text: Math.round(volumeSlider.value)
                                    color: "#e6ebff"
                                    font.pixelSize: 10
                                    Layout.alignment: Qt.AlignHCenter
                                }
                                Label {
                                    text: " " + channelStrip.channelNumber + " "
                                    color: "#aebbe2"
                                    font.pixelSize: 11
                                    Layout.alignment: Qt.AlignHCenter
                                }
                            }
                        }
                    }

                    Frame {
                        Layout.preferredWidth: 88
                        Layout.fillHeight: true
                        padding: 6
                        background: Rectangle { color: "#1a2453"; radius: 9; border.color: "#c19b57"; border.width: 1 }
                        ColumnLayout {
                            anchors.fill: parent
                            spacing: 8
                            Label {
                                text: "MASTER"
                                color: "#fff0cc"
                                font.pixelSize: 11
                                font.bold: true
                                Layout.alignment: Qt.AlignHCenter
                            }
                            Item { Layout.fillHeight: true }
                            Slider {
                                id: masterSlider
                                Layout.fillHeight: true
                                Layout.alignment: Qt.AlignHCenter
                                Layout.preferredWidth: 38
                                orientation: Qt.Vertical
                                from: 0
                                to: 127
                                value: 110
                                background: Rectangle {
                                    x: (parent.width - width) / 2
                                    width: 5
                                    height: parent.height
                                    radius: 3
                                    color: "#080d2b"
                                    border.color: "#9d865e"
                                    Rectangle {
                                        anchors.bottom: parent.bottom
                                        width: parent.width
                                        height: parent.height * masterSlider.visualPosition
                                        color: "#e1a94f"
                                        radius: 3
                                    }
                                }
                                handle: Rectangle {
                                    x: (parent.width - width) / 2
                                    y: masterSlider.topPadding + masterSlider.visualPosition * (masterSlider.availableHeight - height)
                                    width: 32
                                    height: 18
                                    radius: 4
                                    color: "#34364a"
                                    border.color: "#f0d8a6"
                                    Rectangle { anchors.centerIn: parent; width: 20; height: 2; color: "#fff0cc" }
                                }
                            }
                            Label {
                                text: Math.round(masterSlider.value)
                                color: "#fff0cc"
                                font.pixelSize: 11
                                Layout.alignment: Qt.AlignHCenter
                            }
                            Label {
                                text: "MASTER"
                                color: "#fff0cc"
                                font.pixelSize: 9
                                Layout.alignment: Qt.AlignHCenter
                            }
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: "REVERB     CHORUS     DELAY"
                        color: "#aebbe2"
                        font.pixelSize: 11
                    }
                    Item { Layout.fillWidth: true }
                    Label {
                        text: "Interface visual • motor ainda não conectado"
                        color: "#c9a86a"
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
