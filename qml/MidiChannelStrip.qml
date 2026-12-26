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
                    text: modelData.preset
                    color: control.theme.textMain
                    font.pixelSize: 8
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                ToolButton {
                    text: "×"
                    padding: 1
                    onClicked: control.studio.removeChannelLayer(control.channelNumber - 1, index)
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
}
