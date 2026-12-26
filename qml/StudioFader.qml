import QtQuick
import QtQuick.Controls

Slider {
    id: control
    property string caption: ""
    property bool compact: false
    property real defaultValue: 100
    property var theme: null

    readonly property color _trackBg:      control.theme ? control.theme.faderTrackBg      : "#111315"
    readonly property color _trackBorder:  control.theme ? control.theme.faderTrackBorder  : "#414448"
    readonly property color _accent:       control.theme ? control.theme.accent            : "#C6A15B"
    readonly property color _handleBg:     control.theme ? control.theme.faderHandleBg     : "#2B2E30"
    readonly property color _handleBorder: control.theme ? control.theme.faderHandleBorder : "#A7A69F"
    readonly property color _handleCenter: control.theme ? control.theme.faderHandleCenter : "#E7E4D9"
    readonly property color _handleLine:   control.theme ? control.theme.faderHandleLine   : "#6E706D"

    implicitWidth: compact ? 38 : 48
    implicitHeight: compact ? 150 : 210
    hoverEnabled: true
    ToolTip.visible: hovered && pressed
    ToolTip.delay: 250
    ToolTip.text: control.caption + ": " + Math.round(control.value)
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
        color: control._trackBg
        border.color: control._trackBorder
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: parent.height * (1 - control.visualPosition)
            radius: 3
            color: control._accent
        }
    }
    handle: Rectangle {
        x: (control.width - width) / 2
        y: control.topPadding + control.visualPosition * (control.availableHeight - height)
        width: compact ? 30 : 36
        height: compact ? 18 : 21
        radius: 4
        color: control._handleBg
        border.color: control._handleBorder
        border.width: 1
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 2; color: control._handleCenter }
        Rectangle { anchors.centerIn: parent; width: parent.width * 0.62; height: 1; y: 4; color: control._handleLine }
    }
    TapHandler {
        acceptedButtons: Qt.LeftButton
        onDoubleTapped: control.value = control.defaultValue
    }
}
