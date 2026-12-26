import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: control
    required property int channelNumber
    required property var channelData
    required property var studio
    required property var theme
    signal assignInstrument(int channel, string soundFont)

    Layout.fillWidth: true
    Layout.fillHeight: true
    Layout.minimumWidth: 72
    padding: 5
    background: Rectangle { color: control.theme.surface; radius: 9; border.color: control.theme.line }

    ColumnLayout {
        anchors.fill: parent
        spacing: 5

        Label {
            text: "CH " + control.channelNumber
            color: control.theme.textMain
            font.pixelSize: 11
            font.bold: true
            Layout.alignment: Qt.AlignHCenter
        }

        StudioKnob {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 60
            Layout.preferredHeight: 82
            caption: "PAN"
            resetValue: 50
            theme: control.theme
            value: control.channelData.pan * 100
            onMoved: control.studio.setChannelPan(control.channelNumber - 1, value / 100.0)
            onResetRequested: control.studio.setChannelPan(control.channelNumber - 1, resetValue / 100.0)
        }

        Button {
            Layout.fillWidth: true
            Layout.preferredHeight: 38
            text: control.channelData.preset.length ? control.channelData.preset : "Atribuir instrumento"
            font.pixelSize: 9
            // Não usar o campo soundFont do canal: ele pode conter vários nomes
            // concatenados quando existem camadas de SoundFonts diferentes.
            onClicked: control.assignInstrument(control.channelNumber - 1, control.studio.activeSoundFont)
            palette.buttonText: control.theme.textMain
            background: Rectangle { color: control.theme.surfaceRaised; radius: 6; border.color: control.theme.line }
        }

        Label {
            text: control.channelData.soundFont
            color: control.theme.textMuted
            font.pixelSize: 8
            elide: Text.ElideMiddle
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignHCenter
        }

        Repeater {
            model: control.channelData.layers
            delegate: RowLayout {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 2
                Label {
                    text: modelData.preset + "  [" + modelData.lowKey + "–" + modelData.highKey + "]"
                    color: control.theme.textMain
                    font.pixelSize: 8
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                ToolButton {
                    text: "Z"
                    padding: 1
                    font.pixelSize: 8
                    ToolTip.visible: hovered
                    ToolTip.text: "Definir zona de teclas desta camada"
                    onClicked: {
                        zonePopup.layerIndex = index
                        zonePopup.lowKey = modelData.lowKey
                        zonePopup.highKey = modelData.highKey
                        zonePopup.open()
                    }
                }
                ToolButton {
                    text: "×"
                    padding: 1
                    onClicked: control.studio.removeChannelLayer(control.channelNumber - 1, index)
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Label { text: "REV"; color: control.theme.textMuted; font.pixelSize: 7 }
                Slider {
                    Layout.fillWidth: true
                    implicitHeight: 14
                    hoverEnabled: true
                    from: 0
                    to: 127
                    value: control.channelData.reverbSend * 127
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Reverb Send: " + Math.round(value)
                    onMoved: control.studio.setChannelReverbSend(control.channelNumber - 1, value / 127.0)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: "CHO"; color: control.theme.textMuted; font.pixelSize: 7 }
                Slider {
                    Layout.fillWidth: true
                    implicitHeight: 14
                    hoverEnabled: true
                    from: 0
                    to: 127
                    value: control.channelData.chorusSend * 127
                    ToolTip.visible: hovered && pressed
                    ToolTip.text: "Chorus Send: " + Math.round(value)
                    onMoved: control.studio.setChannelChorusSend(control.channelNumber - 1, value / 127.0)
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 3

            Button {
                id: muteButton
                Layout.fillWidth: true
                text: "M"
                checkable: true
                hoverEnabled: true
                ToolTip.visible: hovered
                ToolTip.delay: 400
                ToolTip.text: "Mute — silenciar este canal"
                font.pixelSize: 10
                onClicked: control.studio.setChannelMute(control.channelNumber - 1, checked)
                palette.buttonText: muteButton.checked ? control.theme.textStrong : control.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: muteButton.checked ? control.theme.dangerBg : control.theme.surfaceRaised
                    border.color: muteButton.checked ? control.theme.danger : control.theme.line
                }
                // Binding reasserido a cada mudança do modelo; não quebra com o clique.
                Binding {
                    target: muteButton
                    property: "checked"
                    value: control.channelData.muted
                }
            }

            Button {
                id: soloButton
                Layout.fillWidth: true
                text: "S"
                checkable: true
                hoverEnabled: true
                ToolTip.visible: hovered
                ToolTip.delay: 400
                ToolTip.text: "Solo — ouvir somente este canal"
                font.pixelSize: 10
                onClicked: control.studio.setChannelSolo(control.channelNumber - 1, checked)
                palette.buttonText: soloButton.checked ? control.theme.textStrong : control.theme.textMuted
                background: Rectangle {
                    radius: 5
                    color: soloButton.checked ? control.theme.soloBg : control.theme.surfaceRaised
                    border.color: soloButton.checked ? control.theme.accent : control.theme.line
                }
                Binding {
                    target: soloButton
                    property: "checked"
                    value: control.channelData.solo
                }
            }
        }

        Label { text: "VOLUME"; color: control.theme.textMuted; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }

        StudioFader {
            Layout.fillHeight: true
            Layout.alignment: Qt.AlignHCenter
            compact: true
            theme: control.theme
            value: control.channelData.volume * 127
            onMoved: control.studio.setChannelVolume(control.channelNumber - 1, value / 127.0)
        }

        Label { text: Math.round(control.channelData.volume * 127); color: control.theme.textMain; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
        Label { text: String(control.channelNumber); color: control.theme.textMuted; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
    }
    Popup {
        id: zonePopup
        modal: true
        width: 270
        padding: 14
        anchors.centerIn: Overlay.overlay
        property int layerIndex: -1
        property int lowKey: 0
        property int highKey: 127

        background: Rectangle {
            color: control.theme.surfaceRaised
            radius: 9
            border.color: control.theme.lineStrong
        }

        ColumnLayout {
            width: parent.width
            spacing: 9
            Label {
                text: "ZONA DE TECLADO · CANAL " + control.channelNumber
                color: control.theme.textMain
                font.bold: true
                font.pixelSize: 11
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Nota inicial"; color: control.theme.textMuted; Layout.fillWidth: true }
                SpinBox {
                    from: 0
                    to: 127
                    value: zonePopup.lowKey
                    onValueModified: zonePopup.lowKey = value
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Label { text: "Nota final"; color: control.theme.textMuted; Layout.fillWidth: true }
                SpinBox {
                    from: 0
                    to: 127
                    value: zonePopup.highKey
                    onValueModified: zonePopup.highKey = value
                }
            }
            Label {
                text: "Faixa MIDI: " + zonePopup.lowKey + " a " + zonePopup.highKey
                color: zonePopup.lowKey <= zonePopup.highKey ? control.theme.accent : control.theme.danger
                font.pixelSize: 9
            }
            RowLayout {
                Layout.fillWidth: true
                Item { Layout.fillWidth: true }
                Button { text: "Cancelar"; onClicked: zonePopup.close() }
                Button {
                    text: "Aplicar"
                    enabled: zonePopup.lowKey <= zonePopup.highKey
                    onClicked: {
                        control.studio.setLayerKeyRange(control.channelNumber - 1,
                                                         zonePopup.layerIndex,
                                                         zonePopup.lowKey,
                                                         zonePopup.highKey)
                        zonePopup.close()
                    }
                }
            }
        }
    }

}
