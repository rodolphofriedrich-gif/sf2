import QtQuick
import QtQuick.Controls

ScrollBar {
    id: root
    property var theme

    policy: ScrollBar.AsNeeded
    width: 10
    interactive: true
    minimumSize: 0.08

    background: Rectangle {
        color: "transparent"
    }

    contentItem: Rectangle {
        implicitWidth: 6
        radius: width / 2
        color: root.pressed ? root.theme.scrollbarPressed
                            : root.hovered ? root.theme.scrollbarHover
                                           : root.theme.scrollbarThumb
        opacity: root.active ? 1.0 : 0.72
    }
}
