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
        color: "#111315"
        border.color: "#414448"
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * (1 - control.visualPosition)
            radius: 3
            color: "#C6A15B"
        }
    }
    handle: Rectangle {
        x: (control.width - width) / 2
        y: control.topPadding + control.visualPosition * (control.availableHeight - height)
        width: compact ? 30 : 36
        height: compact ? 18 : 21
        radius: 4
        color: "#2B2E30"
        border.color: "#A7A69F"
        border.width: 1
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 2; color: "#E7E4D9" }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 1; y: 4; color: "#6E706D" }
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: control.value = control.defaultValue
    }
}
