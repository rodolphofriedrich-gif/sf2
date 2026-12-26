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

        RowLayout {
            Label { text: "EDIÇÃO DE TIMBRE"; color: appWindow.textMain; font.pixelSize: 19; font.bold: true }
            Item { Layout.fillWidth: true }
            Label { text: "PAINEL DE SÍNTESE"; color: appWindow.accent; font.pixelSize: 10 }
        }

        Label {
            text: "Painel inspirado em sintetizadores analógicos, com controles táteis e leitura clara."
            color: appWindow.textMuted
            font.pixelSize: 12
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: appWindow.line }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            columns: 4
            rowSpacing: 10
            columnSpacing: 10

            Repeater {
                model: [
                    { section: "OSCILLATOR", knobs: ["Octave", "Tune", "Fine", "Pulse"] },
                    { section: "FILTER",     knobs: ["Cutoff", "Resonance", "Key Track", "Drive"] },
                    { section: "ENVELOPE",   knobs: ["Attack", "Decay", "Sustain", "Release"] },
                    { section: "MODULATION", knobs: ["Rate", "Depth", "Delay", "Mix"] }
                ]
                delegate: Frame {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    background: Rectangle { color: appWindow.panel; radius: 9; border.color: appWindow.line }

                    ColumnLayout {
                        anchors.fill: parent

                        Label {
                            text: modelData.section
                            color: appWindow.theme.sectionHeader
                            font.pixelSize: 11
                            font.bold: true
                        }

                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 2
                            rowSpacing: 6
                            columnSpacing: 6

                            Repeater {
                                model: modelData.knobs
                                delegate: StudioKnob {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    caption: modelData
                                    value: 50
                                    enabled: false
                                    theme: appWindow.theme
                                }
                            }
                        }
                    }
                }
            }
        }

        Label {
            text: "A disponibilidade de cada parâmetro dependerá do instrumento e dos recursos reais do motor."
            color: appWindow.accent
            font.pixelSize: 10
        }
    }
}
