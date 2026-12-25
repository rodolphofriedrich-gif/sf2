import QtQuick
import QtQuick.Controls

Slider {
    id: control
    property string caption: ""
    property bool compact: false
    property real defaultValue: 100
    implicitWidth: compact ? 38 : 48
    implicitHeight: compact ? 150 : 210
    orientation: Qt.Vertical
    from: 0
    to: 127
    value: 100

    background: Rectangle {
        x: (control.width - width) / 2
        y: 2
        width: 6
        height: control.availableHeight - 4
        radius: 3
        color: "#0B1019"
        border.color: "#344256"
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * control.visualPosition
            radius: 3
            color: "#38BDF8"
        }
    }
    handle: Rectangle {
        x: (control.width - width) / 2
        y: control.topPadding + (1 - control.visualPosition) * (control.availableHeight - height)
        width: compact ? 30 : 36
        height: compact ? 18 : 21
        radius: 4
        color: "#263447"
        border.color: "#B8C7D9"
        border.width: 1
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 2; color: "#E8F6FF" }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 1; y: 4; color: "#71839B" }
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: control.value = control.defaultValue
    }
}
