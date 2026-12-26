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

        Label { text: "CONFIGURAÇÕES"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
        Label { text: "Preferências gerais e comportamento do FluidSynth Studio."; color: appWindow.textMuted; font.pixelSize: 12 }
        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        Frame {
            Layout.fillWidth: true
            background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }
            ColumnLayout {
                anchors.fill: parent
                Label { text: "INTERFACE"; color: appWindow.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Tema visual"; color: appWindow.textMain; Layout.fillWidth: true }
                    Label { text: "Grafite • DAW"; color: appWindow.textMuted }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Idioma da interface"; color: appWindow.textMain; Layout.fillWidth: true }
                    Label { text: "Português (Brasil)"; color: appWindow.textMuted }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: "Versão"; color: appWindow.textMain; Layout.fillWidth: true }
                    Label { text: "0.3.0"; color: appWindow.textMuted; font.family: appWindow.theme.technicalFont }
                }
                Button {
                    text: "Sobre o FluidSynth Studio Linux"
                    onClicked: appWindow.openAboutDialog()
                    palette.buttonText: appWindow.textMain
                    background: Rectangle { color: appWindow.theme.surfaceRaised; radius: 6; border.color: appWindow.line }
                }
            }
        }

        Frame {
            Layout.fillWidth: true
            background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }
            ColumnLayout {
                anchors.fill: parent
                Label { text: "MOTOR FLUIDSYNTH"; color: appWindow.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                Label {
                    text: "O aplicativo utiliza uma instância própria da biblioteca FluidSynth instalada no sistema. Suas configurações ficam isoladas e não substituem nem alteram o FluidSynth, Qsynth ou REAPER."
                    color: appWindow.textMuted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        Item { Layout.fillHeight: true }

        Label {
            text: "Preferências avançadas e seleção de idioma ainda não estão disponíveis nesta versão."
            color: appWindow.accent
            font.pixelSize: 10
            wrapMode: Text.WordWrap
        }
    }
}
