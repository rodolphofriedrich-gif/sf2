import QtQuick
import QtQuick.Controls

Dial {
    id: control
    property string caption: ""
    property string suffix: ""
    property real resetValue: 50
    property var theme: null
    signal resetRequested()
    signal wheelEdited(real editedValue)

    readonly property color _outerBg:      control.theme ? control.theme.knobOuterBg : "#151520"
    readonly property color _outerBorder:  control.theme ? control.theme.knobOuterBorder : "#3D3D56"
    readonly property color _innerBg:      control.theme ? control.theme.knobInnerBg : "#1E1E29"
    readonly property color _innerBorder:  control.theme ? control.theme.knobInnerBorder : "#3D3D56"
    readonly property color _pointer:      control.theme ? control.theme.knobPointer : "#C4B5FD"
    readonly property color _captionColor: control.theme ? control.theme.knobCaption : "#B4B2C8"

    implicitWidth: 58
    implicitHeight: 69
    hoverEnabled: true
    activeFocusOnTab: true
    inputMode: Dial.Vertical
    from: 0
    to: 100
    value: 50
    stepSize: 1
    snapMode: Dial.NoSnap

    ToolTip.visible: hovered && pressed
    ToolTip.delay: 180
    ToolTip.text: control.caption + ": " + Math.round(control.value) + control.suffix

    background: Item {
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -5
            width: 44
            height: 44
            radius: 22
            color: control._outerBg
            border.color: control.visualFocus || control.hovered || control.pressed
                          ? control.theme.accent : control._outerBorder
            border.width: 1.5
        }
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -5
            width: 37
            height: 37
            radius: 18.5
            color: control._innerBg
            border.color: control._innerBorder
            border.width: 1
        }
        Rectangle {
            width: 6
            height: 6
            radius: 3
            color: control._pointer
            x: 29 + Math.sin(((-135 + ((control.value - control.from) /
                Math.max(1, control.to - control.from)) * 270) * Math.PI) / 180) * 16 - 3
            y: 17.5 - Math.cos(((-135 + ((control.value - control.from) /
                Math.max(1, control.to - control.from)) * 270) * Math.PI) / 180) * 16
        }
    }

    handle: Item { width: 1; height: 1; visible: false }

    Label {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        text: control.caption
        color: control._captionColor
        font.pixelSize: 11
        elide: Text.ElideRight
    }

    Behavior on scale { NumberAnimation { duration: 90 } }
    onHoveredChanged: scale = hovered ? 1.03 : 1.0

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const step = event.angleDelta.y > 0 ? 1 : -1
            control.value = Math.max(control.from, Math.min(control.to,
                control.value + step * (event.modifiers & Qt.ShiftModifier ? 0.2 : 1)))
            control.wheelEdited(control.value)
            event.accepted = true
        }
    }
}
