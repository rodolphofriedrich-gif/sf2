import QtQuick
import QtQuick.Controls

Dial {
    id: control
    property string caption: ""
    property real sourceValue: 50
    property string suffix: ""
    property real resetValue: 50
    property var theme: null
    signal resetRequested()
    signal valueEdited(real editedValue)

    readonly property color _outerBg:      control.theme ? control.theme.knobOuterBg : "#151520"
    readonly property color _outerBorder:  control.theme ? control.theme.knobOuterBorder : "#3D3D56"
    readonly property color _innerBg:      control.theme ? control.theme.knobInnerBg : "#1E1E29"
    readonly property color _innerBorder:  control.theme ? control.theme.knobInnerBorder : "#3D3D56"
    readonly property color _pointer:      control.theme ? control.theme.knobPointer : "#C4B5FD"
    readonly property color _captionColor: control.theme ? control.theme.knobCaption : "#B4B2C8"
    readonly property real _normalized: Math.max(0, Math.min(1,
        (control.value - control.from) / Math.max(0.000001, control.to - control.from)))
    readonly property real _pointerAngle: -135 + _normalized * 270

    implicitWidth: 60
    implicitHeight: 69
    // Desabilita handlers internos do Dial que competem com o StudioDragArea.
    enabled: false
    hoverEnabled: true
    activeFocusOnTab: true
    inputMode: Dial.Vertical
    from: 0
    to: 100
    value: dragArea.value
    stepSize: 1
    snapMode: Dial.NoSnap

    ToolTip.visible: dragArea.containsMouse && dragArea.pressed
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
            border.color: control.visualFocus || dragArea.containsMouse || dragArea.pressed
                          ? (control.theme ? control.theme.accent : "#9D6BFF")
                          : control._outerBorder
            border.width: 1.5
        }

        Canvas {
            id: dialArc
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.clearRect(0, 0, width, height)
                const cx = width / 2
                const cy = height / 2 - 5
                const radius = 21
                const start = 135 * Math.PI / 180
                const end = 405 * Math.PI / 180

                ctx.lineWidth = 3
                ctx.lineCap = "round"
                ctx.strokeStyle = "#2C2C3D"
                ctx.beginPath()
                ctx.arc(cx, cy, radius, start, end, false)
                ctx.stroke()

                if (control._normalized > 0.0001) {
                    const gradient = ctx.createLinearGradient(9, 0, width - 9, 0)
                    gradient.addColorStop(0, "#7C3AED")
                    gradient.addColorStop(1, "#C4B5FD")
                    ctx.strokeStyle = gradient
                    ctx.beginPath()
                    ctx.arc(cx, cy, radius, start,
                            start + (end - start) * control._normalized, false)
                    ctx.stroke()
                }
            }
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
            x: (parent.width - width) / 2
            y: parent.height / 2 - 5 - height
            width: 2
            height: 15
            radius: 1
            color: control._pointer
            transform: Rotation {
                origin.x: 1
                origin.y: 15
                angle: control._pointerAngle
            }
        }

        Rectangle {
            x: parent.width / 2 - 3
            y: parent.height / 2 - 8
            width: 6
            height: 6
            radius: 3
            color: control._pointer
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

    StudioDragArea {
        id: dragArea
        enabled: true
        width: 44
        height: 44
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -5
        z: 10
        targetControl: control
        sourceValue: control.sourceValue
        axis: "vertical"
        minimumValue: control.from
        maximumValue: control.to
        resetValue: control.resetValue
        sensitivity: 135
        dialClickToPosition: true
        shiftCentersDial: control.caption === "PAN"
    }

    Connections {
        target: dragArea
        function onValueEdited(editedValue) { control.valueEdited(editedValue) }
    }

    onValueChanged: dialArc.requestPaint()
    onFromChanged: dialArc.requestPaint()
    onToChanged: dialArc.requestPaint()
    Behavior on scale { NumberAnimation { duration: 90 } }
    Connections {
        target: dragArea
        function onContainsMouseChanged() {
            control.scale = dragArea.containsMouse ? 1.03 : 1.0
        }
    }
}
