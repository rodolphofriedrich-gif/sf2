import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Slider {
    id: control
    property string caption: ""
    property bool compact: false
    property real defaultValue: 100
    property var theme: null
    property bool showDbScale: false
    signal exactValueEdited(real value)
    signal resetRequested()

    readonly property color _trackBg:      control.theme ? control.theme.faderTrackBg : "#121218"
    readonly property color _trackBorder:  control.theme ? control.theme.faderTrackBorder : "#3D3D56"
    readonly property color _accent:       control.theme ? control.theme.accent : "#9D6BFF"
    readonly property color _handleBg:     control.theme ? control.theme.faderHandleBg : "#2A2A3A"
    readonly property color _handleBorder: control.theme ? control.theme.faderHandleBorder : "#8B5CF6"
    readonly property color _handleCenter: control.theme ? control.theme.faderHandleCenter : "#C4B5FD"
    readonly property color _handleLine:   control.theme ? control.theme.faderHandleLine : "#7C3AED"

    implicitWidth: showDbScale ? 84 : 40
    implicitHeight: compact ? 94 : 180
    orientation: Qt.Vertical
    from: 0
    to: 127
    value: 100
    hoverEnabled: true
    activeFocusOnTab: true

    ToolTip.visible: dragArea.pressed
    ToolTip.delay: 180
    ToolTip.text: control.caption + ": " + Math.round(control.value) +
                  (control.showDbScale ? " · escala aproximada em dB" : "")

    background: Item {
        anchors.fill: parent

        Repeater {
            model: control.showDbScale ? [
                { label: "0", value: 127 },
                { label: "-6", value: 64 },
                { label: "-12", value: 32 },
                { label: "-24", value: 8 },
                { label: "−∞", value: 0 }
            ] : []

            delegate: Item {
                required property var modelData
                width: parent.width
                height: 13
                y: control.topPadding +
                   (1 - modelData.value / 127.0) * (control.availableHeight - height)

                Text {
                    x: 0
                    width: 23
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.label
                    color: control.theme ? control.theme.textMuted : "#9997B2"
                    font.pixelSize: 11
                    font.family: control.theme ? control.theme.technicalFont : "monospace"
                    horizontalAlignment: Text.AlignRight
                    verticalAlignment: Text.AlignVCenter
                }
                Rectangle {
                    x: 27
                    anchors.verticalCenter: parent.verticalCenter
                    width: 6
                    height: 1
                    color: control._trackBorder
                }
            }
        }

        Rectangle {
            x: control.showDbScale ? control.width - 21 : (control.width - width) / 2
            y: 3
            width: 6
            height: control.availableHeight - 6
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
    }

    handle: Rectangle {
        x: control.showDbScale ? control.width - 36 : (control.width - width) / 2
        y: control.topPadding + control.visualPosition * (control.availableHeight - height)
        width: compact ? 36 : 38
        height: compact ? 16 : 21
        radius: 4
        color: control._handleBg
        border.color: control.visualFocus || dragArea.containsMouse ? control._accent : control._handleBorder
        border.width: control.visualFocus || dragArea.containsMouse ? 2 : 1
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.62
            height: 2
            color: control._handleCenter
        }
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.62
            height: 1
            y: 4
            color: control._handleLine
        }
    }

    Popup {
        id: valueEditor
        width: 158
        height: 62
        padding: 7
        anchors.centerIn: Overlay.overlay
        modal: false
        focus: true
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
        background: Rectangle {
            color: control.theme ? control.theme.surfaceRaised : "#1E1E29"
            radius: 7
            border.color: control.theme ? control.theme.accent : "#9D6BFF"
        }
        contentItem: RowLayout {
            spacing: 6
            Label {
                text: control.caption
                color: control.theme ? control.theme.textMain : "#F1F0F7"
                font.pixelSize: 11
            }
            SpinBox {
                id: exactValue
                Layout.fillWidth: true
                from: 0
                to: 127
                value: Math.round(control.value)
                onValueModified: {
                    control.value = value
                    control.exactValueEdited(value)
                    control.moved()
                    valueEditor.close()
                }
            }
        }
        onOpened: exactValue.value = Math.round(control.value)
    }

    StudioDragArea {
        id: dragArea
        anchors.fill: parent
        z: 10
        targetControl: control
        axis: "vertical"
        absolutePosition: true
        minimumValue: control.from
        maximumValue: control.to
        resetValue: control.defaultValue
        onResetRequested: control.resetRequested()
    }
}
