import QtQuick
import QtQuick.Controls

Dial {
    id: control
    property string caption: ""
    property string suffix: ""
    property real resetValue: 50
    property var theme: null
    signal resetRequested()

    readonly property color _outerBg:      control.theme ? control.theme.knobOuterBg      : "#151719"
    readonly property color _outerBorder:  control.theme ? control.theme.knobOuterBorder  : "#777873"
    readonly property color _innerBg:      control.theme ? control.theme.knobInnerBg      : "#2B2D2F"
    readonly property color _innerBorder:  control.theme ? control.theme.knobInnerBorder  : "#555753"
    readonly property color _pointer:      control.theme ? control.theme.knobPointer      : "#D6A34A"
    readonly property color _captionColor: control.theme ? control.theme.knobCaption      : "#B7B4AA"

    hoverEnabled: true
    ToolTip.visible: hovered && pressed
    ToolTip.delay: 250
    ToolTip.text: control.caption + ": " + Math.round(control.value) + control.suffix

    implicitWidth: 78
    implicitHeight: 92
    from: 0
    to: 100
    value: 50
    snapMode: Dial.SnapAlways
    stepSize: 1

    background: Item {
        // Handler no mesmo alvo dos cliques — observa duplo clique sem
        // substituir o gesto de arrastar usado para alterar o valor.
        TapHandler {
            acceptedButtons: Qt.LeftButton
            gesturePolicy: TapHandler.WithinBounds
            onDoubleTapped: control.resetRequested()
        }
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -6
            width: Math.min(parent.width, parent.height - 14)
            height: width
            radius: width / 2
            color: control._outerBg
            border.color: control._outerBorder
            border.width: 2
        }
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -6
            width: Math.min(parent.width, parent.height - 24)
            height: width
            radius: width / 2
            color: control._innerBg
            border.color: control._innerBorder
            border.width: 1
        }
        Rectangle {
            width: 3
            height: Math.max(15, Math.min(24, parent.height * 0.25))
            radius: 2
            color: control._pointer
            x: parent.width / 2 - width / 2
            y: parent.height / 2 - height - 6
            rotation: -135 + ((control.value - control.from) / (control.to - control.from)) * 270
            transformOrigin: Item.Bottom
        }
    }

    handle: Item { width: 1; height: 1; visible: false }

    Label {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: control.caption + (control.suffix.length ? "  " + control.suffix : "")
        color: control._captionColor
        font.pixelSize: 10
    }
}
