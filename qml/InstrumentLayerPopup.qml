import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Popup {
    id: root
    required property var studio
    required property var theme
    property int trackIndex: -1
    property int layerIndex: -1
    property var trackData: ({})
    property string trackName: ""
    signal requestReplacePreset(int trackIndex, int layerIndex, string soundFont)
    readonly property var layerData: (trackData && layerIndex >= 0 && trackData.layers && layerIndex < trackData.layers.length) ? trackData.layers[layerIndex] : ({})

    modal: true
    focus: true
    width: 500
    padding: 18
    anchors.centerIn: Overlay.overlay
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    background: Rectangle {
        color: root.theme.surfaceRaised
        radius: 11
        border.color: root.theme.lineStrong
    }

    ColumnLayout {
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Label {
                text: "INSTRUMENTO"
                color: root.theme.sectionHeader
                font.pixelSize: 12
                font.bold: true
            }
            Item { Layout.fillWidth: true }
            Label {
                text: root.trackName
                color: root.theme.accent
                font.pixelSize: 11
            }
        }

        Label {
            text: root.layerData.preset || "Instrumento"
            color: root.theme.textMain
            font.pixelSize: 16
            font.bold: true
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
        Label {
            text: (root.layerData.soundFont || "") + " · Banco " +
                  (root.layerData.bank || 0) + " · Programa " + (root.layerData.program || 0)
            color: root.theme.textMuted
            font.pixelSize: 11
            elide: Text.ElideMiddle
            Layout.fillWidth: true
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: root.theme.line }

        RowLayout {
            Layout.fillWidth: true
            Label { text: "Volume"; color: root.theme.textMuted; Layout.preferredWidth: 82 }
            Slider {
                id: layerVolume
                Layout.fillWidth: true
                implicitHeight: 22
                from: 0
                to: 1
                Binding {
                    target: layerVolume
                    property: "value"
                    value: root.layerData.volume === undefined ? 1 : root.layerData.volume
                    when: !layerVolume.pressed
                }
                onMoved: root.studio.setLayerVolume(root.trackIndex, root.layerIndex, value)
                handle: Rectangle {
                    width: 14
                    height: 14
                    radius: 4
                    x: layerVolume.leftPadding + layerVolume.visualPosition * (layerVolume.availableWidth - width)
                    y: layerVolume.topPadding + (layerVolume.availableHeight - height) / 2
                    color: root.theme.accent
                    border.color: root.theme.textStrong
                }
            }
            Label {
                text: Math.round(layerVolume.value * 100) + "%"
                color: root.theme.textMain
                font.pixelSize: 12
                Layout.preferredWidth: 60
                horizontalAlignment: Text.AlignRight
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Label { text: "Pan"; color: root.theme.textMuted; Layout.preferredWidth: 82 }
            Slider {
                id: layerPan
                Layout.fillWidth: true
                implicitHeight: 22
                from: 0
                to: 1
                Binding {
                    target: layerPan
                    property: "value"
                    value: root.layerData.pan === undefined ? 0.5 : root.layerData.pan
                    when: !layerPan.pressed
                }
                onMoved: root.studio.setLayerPan(root.trackIndex, root.layerIndex, value)
                handle: Rectangle {
                    width: 14
                    height: 14
                    radius: 4
                    x: layerPan.leftPadding + layerPan.visualPosition * (layerPan.availableWidth - width)
                    y: layerPan.topPadding + (layerPan.availableHeight - height) / 2
                    color: root.theme.accent
                    border.color: root.theme.textStrong
                }
            }
            Label {
                text: layerPan.value < 0.48 ? "L " + Math.round((0.5-layerPan.value)*200) :
                      layerPan.value > 0.52 ? "R " + Math.round((layerPan.value-0.5)*200) : "C"
                color: root.theme.textMain
                font.pixelSize: 11
                Layout.preferredWidth: 68
                Layout.rightMargin: 8
                horizontalAlignment: Text.AlignRight
                verticalAlignment: Text.AlignVCenter
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: root.theme.line }

        Label { text: "ZONA DE TECLADO"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
        RowLayout {
            Layout.fillWidth: true
            Label { text: "Nota inicial"; color: root.theme.textMuted; Layout.fillWidth: true }
            SpinBox {
                id: lowKey
                from: 0
                to: highKey.value
                Binding {
                    target: lowKey
                    property: "value"
                    value: root.layerData.lowKey === undefined ? 0 : root.layerData.lowKey
                    when: !lowKey.activeFocus
                }
                onValueModified: root.studio.setLayerKeyRange(root.trackIndex, root.layerIndex,
                                                               value, highKey.value)
            }
            Label { text: "Nota final"; color: root.theme.textMuted; Layout.fillWidth: true }
            SpinBox {
                id: highKey
                from: lowKey.value
                to: 127
                Binding {
                    target: highKey
                    property: "value"
                    value: root.layerData.highKey === undefined ? 127 : root.layerData.highKey
                    when: !highKey.activeFocus
                }
                onValueModified: root.studio.setLayerKeyRange(root.trackIndex, root.layerIndex,
                                                               lowKey.value, value)
            }
        }

        Rectangle { Layout.fillWidth: true; height: 1; color: root.theme.line }

        Label { text: "ENVIOS DE EFEITOS · TRIM DA FAIXA"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
        RowLayout {
            Layout.fillWidth: true
            Label { text: "REV"; color: root.theme.textMuted; Layout.preferredWidth: 82 }
            Slider {
                id: reverbTrim
                Layout.fillWidth: true
                implicitHeight: 22
                from: 0
                to: 127
                Binding {
                    target: reverbTrim
                    property: "value"
                    value: root.layerData.reverbSend === undefined ? 64 : root.layerData.reverbSend
                    when: !reverbTrim.pressed
                }
                onMoved: root.studio.setLayerReverbSend(root.trackIndex, root.layerIndex, Math.round(value))
                handle: Rectangle {
                    width: 14
                    height: 14
                    radius: 4
                    x: reverbTrim.leftPadding + reverbTrim.visualPosition * (reverbTrim.availableWidth - width)
                    y: reverbTrim.topPadding + (reverbTrim.availableHeight - height) / 2
                    color: root.theme.accent
                    border.color: root.theme.textStrong
                }
            }
            Label {
                text: Math.round(reverbTrim.value) + (Math.round(reverbTrim.value) === 64 ? " · neutro" : "")
                color: root.theme.textMain
                font.pixelSize: 11
                Layout.preferredWidth: 88
                Layout.rightMargin: 8
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Label { text: "CHO"; color: root.theme.textMuted; Layout.preferredWidth: 82 }
            Slider {
                id: chorusTrim
                Layout.fillWidth: true
                implicitHeight: 22
                from: 0
                to: 127
                Binding {
                    target: chorusTrim
                    property: "value"
                    value: root.layerData.chorusSend === undefined ? 0 : root.layerData.chorusSend
                    when: !chorusTrim.pressed
                }
                onMoved: root.studio.setLayerChorusSend(root.trackIndex, root.layerIndex, Math.round(value))
                handle: Rectangle {
                    width: 14
                    height: 14
                    radius: 4
                    x: chorusTrim.leftPadding + chorusTrim.visualPosition * (chorusTrim.availableWidth - width)
                    y: chorusTrim.topPadding + (chorusTrim.availableHeight - height) / 2
                    color: root.theme.accent
                    border.color: root.theme.textStrong
                }
            }
            Label {
                text: "+" + Math.round(chorusTrim.value)
                color: root.theme.textMain
                font.pixelSize: 11
                Layout.preferredWidth: 88
                Layout.rightMargin: 8
                horizontalAlignment: Text.AlignRight
            }
        }
        Label {
            text: "REV efetivo = faixa + (trim − 64) · CHO efetivo = faixa + trim"
            color: root.theme.textSoft
            font.pixelSize: 12
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Button {
                text: root.layerData.muted ? "Desmutar" : "Mute"
                Layout.minimumHeight: 32
                font.pixelSize: 11
                onClicked: root.studio.setLayerMute(root.trackIndex, root.layerIndex, !root.layerData.muted)
                palette.buttonText: root.layerData.muted ? root.theme.textStrong : root.theme.textMain
                background: Rectangle {
                    radius: 6
                    color: root.layerData.muted ? root.theme.dangerBg : root.theme.surface
                    border.color: root.layerData.muted ? root.theme.danger : root.theme.line
                }
            }
            Button {
                text: root.layerData.solo ? "Solo ativo" : "Solo"
                Layout.minimumHeight: 32
                font.pixelSize: 11
                onClicked: root.studio.setLayerSolo(root.trackIndex, root.layerIndex, !root.layerData.solo)
                palette.buttonText: root.layerData.solo ? root.theme.textStrong : root.theme.textMain
                background: Rectangle {
                    radius: 6
                    color: root.layerData.solo ? root.theme.soloBg : root.theme.surface
                    border.color: root.layerData.solo ? root.theme.accent : root.theme.line
                }
            }
            Item { Layout.fillWidth: true }
            Button {
                text: "Trocar preset"
                Layout.minimumHeight: 32
                font.pixelSize: 11
                onClicked: {
                    const fontName = root.layerData.soundFont || root.studio.activeSoundFont
                    root.close()
                    root.requestReplacePreset(root.trackIndex, root.layerIndex, fontName)
                }
                palette.buttonText: root.theme.textStrong
                background: Rectangle {
                    color: root.theme.buttonBg
                    radius: 6
                    border.color: parent.visualFocus ? root.theme.textStrong : root.theme.buttonBorder
                    border.width: parent.visualFocus ? 2 : 1
                }
            }
            Button {
                text: "Testar nota"
                Layout.minimumHeight: 32
                font.pixelSize: 11
                onClicked: root.studio.testLayer(root.trackIndex, root.layerIndex)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Button {
                text: "Remover instrumento"
                Layout.minimumHeight: 34
                font.pixelSize: 11
                onClicked: {
                    root.close()
                    root.studio.removeLayer(root.trackIndex, root.layerIndex)
                }
                palette.buttonText: root.theme.dangerText
                background: Rectangle { color: root.theme.dangerBg; radius: 6; border.color: root.theme.dangerBorder }
            }
            Item { Layout.fillWidth: true }
            Button { text: "Fechar"; Layout.minimumHeight: 34; font.pixelSize: 11; onClicked: root.close() }
        }
    }
}
