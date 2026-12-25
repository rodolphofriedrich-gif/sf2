import QtQuick
import QtQuick.Controls

Dial {
    id: control
    property string caption: ""
    property string suffix: ""
    implicitWidth: 78
    implicitHeight: 92
    from: 0
    to: 100
    value: 50
    snapMode: Dial.SnapAlways
    stepSize: 1

    background: Item {
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height - 14)
            height: width
            radius: width / 2
            color: "#080d2b"
            border.color: "#9aa8cb"
            border.width: 2
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(parent.width, parent.height - 24)
            height: width
            radius: width / 2
            color: "#19234f"
            border.color: "#465783"
            border.width: 1
        }
        Rectangle {
            width: 3
            height: Math.max(15, Math.min(24, parent.height * 0.25))
            radius: 2
            color: "#fff0cf"
            x: parent.width / 2 - width / 2
            y: parent.height / 2 - height
            rotation: -135 + ((control.value - control.from) / (control.to - control.from)) * 270
            transformOrigin: Item.Bottom
        }
    }
    handle: Item { width: 1; height: 1; visible: false }

    Label {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: control.caption + (control.suffix.length ? "  " + control.suffix : "")
        color: "#aebbe0"
        font.pixelSize: 10
    }
}
