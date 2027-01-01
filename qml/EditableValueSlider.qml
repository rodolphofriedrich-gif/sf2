import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var theme
    required property string caption
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 0.01
    property int decimals: 2
    property string suffix: ""
    property string prefix: ""
    property bool compact: false
    property bool customSliderMapping: false
    property real sliderFrom: 0
    property real sliderTo: 1
    property real sliderPosition: 0
    property bool skipBlurCommit: false
    signal valueEdited(real newValue)
    signal sliderPositionEdited(real position)

    implicitHeight: compact ? 34 : 52
    Layout.fillWidth: true
    Layout.minimumHeight: compact ? 34 : 52
    Layout.preferredHeight: compact ? 34 : 52

    function formatted(number) {
        return prefix + Number(number).toFixed(decimals) + suffix
    }

    function commitText() {
        const normalized = valueField.text.trim()
            .replace(/,/g, ".")
            .replace(/[^0-9+-.]/g, "")
        const parsed = Number(normalized)
        if (!Number.isFinite(parsed) || normalized.length === 0) {
            valueField.text = formatted(value)
            return false
        }
        const bounded = Math.max(from, Math.min(to, parsed))
        const snapped = from + Math.round((bounded - from) / Math.max(stepSize, 0.000001)) *
                        Math.max(stepSize, 0.000001)
        const result = Math.max(from, Math.min(to, Number(snapped.toFixed(decimals + 3))))
        valueEdited(result)
        valueField.text = formatted(result)
        return true
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: root.compact ? 0 : 2
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: root.caption
                color: root.theme.textMuted
                font.pixelSize: root.compact ? 9 : 11
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            TextField {
                id: valueField
                Layout.preferredWidth: root.compact ? 48 : 88
                Layout.preferredHeight: root.compact ? 20 : 25
                text: root.formatted(root.value)
                enabled: root.enabled
                selectByMouse: true
                horizontalAlignment: Text.AlignRight
                font.pixelSize: root.compact ? 9 : 11
                font.family: root.theme.technicalFont
                color: root.theme.textMain
                leftPadding: 5
                rightPadding: 5
                background: Rectangle {
                    radius: 4
                    color: valueField.activeFocus ? root.theme.surfaceSelected : root.theme.surfaceDeep
                    border.color: valueField.activeFocus ? root.theme.accent : root.theme.line
                }
                onActiveFocusChanged: {
                    if (activeFocus)
                        selectAll()
                    else if (root.skipBlurCommit)
                        root.skipBlurCommit = false
                    else
                        root.commitText()
                }
                onAccepted: {
                    root.skipBlurCommit = true
                    root.commitText()
                    focus = false
                }
                Keys.onEscapePressed: event => {
                    text = root.formatted(root.value)
                    root.skipBlurCommit = true
                    focus = false
                    event.accepted = true
                }
                WheelHandler {
                    enabled: root.enabled && !valueField.activeFocus
                    onWheel: event => {
                        const direction = event.angleDelta.y > 0 ? 1 : -1
                        root.valueEdited(Math.max(root.from, Math.min(root.to,
                            root.value + direction * root.stepSize)))
                        event.accepted = true
                    }
                }
            }
        }
        Slider {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: root.compact ? 13 : 19
            from: root.customSliderMapping ? root.sliderFrom : root.from
            to: root.customSliderMapping ? root.sliderTo : root.to
            stepSize: root.customSliderMapping ? 1 : root.stepSize
            enabled: root.enabled
            value: root.customSliderMapping ? root.sliderPosition : root.value
            onMoved: {
                if (root.customSliderMapping)
                    root.sliderPositionEdited(value)
                else
                    root.valueEdited(value)
            }
        }
    }

    onValueChanged: {
        if (!valueField.activeFocus)
            valueField.text = formatted(value)
    }
}
