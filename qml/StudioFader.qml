import QtQuick
import QtQuick.Controls

Slider {
    id: control
    property string caption: ""
    property bool compact: false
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
        color: "#080d2b"
        border.color: "#58678f"
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * control.visualPosition
            radius: 3
            color: "#d49a42"
        }
    }
    handle: Rectangle {
        x: (control.width - width) / 2
        y: control.topPadding + control.visualPosition * (control.availableHeight - height)
        width: compact ? 30 : 36
        height: compact ? 18 : 21
        radius: 4
        color: "#252e50"
        border.color: "#d9deed"
        border.width: 1
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 2; color: "#f0e5c9" }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 1; y: 4; color: "#7884a5" }
    }
}
