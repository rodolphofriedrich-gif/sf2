import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: control
    required property int currentPage
    required property var theme
    signal pageSelected(int page)

    padding: 11
    background: Rectangle {
        color: control.theme.surface
        radius: 12
        border.color: control.theme.line
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Label {
            text: "ESTÚDIO"
            color: control.theme.textMuted
            font.pixelSize: 12
            font.bold: true
            Layout.bottomMargin: 8
        }

        Repeater {
            model: [
                { name: "Mixer de faixas",       glyph: "▥" },
                { name: "SoundFonts",             glyph: "♫" },
                { name: "Efeitos",                glyph: "◉" },
                { name: "Edição de timbre",       glyph: "◌" },
                { name: "Cenas",                  glyph: "▣" },
                { name: "Áudio e MIDI",           glyph: "⌁" },
                { name: "Configurações",          glyph: "⚙" }
            ]
            delegate: Button {
                required property var modelData
                required property int index
                Layout.fillWidth: true
                Layout.preferredHeight: 46
                text: modelData.glyph + "    " + modelData.name
                font.pixelSize: 13
                horizontalPadding: 10
                onClicked: control.pageSelected(index)
                palette.buttonText: control.currentPage === index
                                    ? control.theme.textStrong
                                    : control.theme.textMain
                background: Rectangle {
                    radius: 7
                    color: control.currentPage === index
                           ? control.theme.surfaceSelected
                           : "transparent"
                    border.color: parent.visualFocus ? control.theme.accent : "transparent"
                    border.width: parent.visualFocus ? 2 : 0
                    Rectangle {
                        width: 3
                        radius: 2
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        color: control.currentPage === index ? control.theme.accent : "transparent"
                    }
                }
            }
        }

        Item { Layout.fillHeight: true }

        Rectangle { Layout.fillWidth: true; height: 1; color: control.theme.line }

        Label {
            text: "TEMA GRAFITE • WORKSTATION\nVersão 0.4.0 · Em desenvolvimento"
            color: control.theme.textSoft
            font.pixelSize: 11
            lineHeight: 1.35
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }
}
