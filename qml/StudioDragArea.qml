import QtQuick

MouseArea {
    id: root

    required property var targetControl
    required property real sourceValue
    property string axis: "vertical"
    property bool absolutePosition: false
    property bool dialClickToPosition: false
    property bool shiftCentersDial: false
    property real minimumValue: targetControl ? targetControl.from : 0
    property real maximumValue: targetControl ? targetControl.to : 1
    property real resetValue: minimumValue
    property real sensitivity: 120

    // A separate interaction value keeps the source model binding intact.
    property real currentValue: sourceValue
    readonly property real value: currentValue
    property bool _editing: false

    signal valueEdited(real value)
    signal resetRequested()

    property real _startCoordinate: 0
    property real _startValue: 0

    acceptedButtons: Qt.LeftButton
    hoverEnabled: true
    preventStealing: true
    propagateComposedEvents: false
    cursorShape: pressed ? Qt.ClosedHandCursor
                         : (axis === "vertical" ? Qt.SizeVerCursor : Qt.SizeHorCursor)

    Timer {
        id: sourceSyncTimer
        interval: 220
        repeat: false
        onTriggered: {
            root._editing = false
            root.currentValue = root.sourceValue
        }
    }

    onSourceValueChanged: {
        if (!_editing) {
            currentValue = sourceValue
        } else if (Math.abs(sourceValue - currentValue) < 0.0001) {
            _editing = false
            sourceSyncTimer.stop()
            currentValue = sourceValue
        }
    }

    function clampValue(value) {
        return Math.max(minimumValue, Math.min(maximumValue, value))
    }

    function emitValue(value, notifyMoved) {
        if (!targetControl)
            return
        const next = clampValue(value)
        if (Math.abs(next - currentValue) < 0.000001)
            return
        currentValue = next
        _editing = true
        sourceSyncTimer.restart()
        if (notifyMoved !== false && typeof targetControl.moved === "function")
            targetControl.moved()
        valueEdited(next)
    }

    function finishEditing() {
        if (Math.abs(sourceValue - currentValue) < 0.0001) {
            _editing = false
            sourceSyncTimer.stop()
            currentValue = sourceValue
        } else {
            sourceSyncTimer.restart()
        }
    }

    function coordinate(mouse) {
        return axis === "vertical" ? mouse.y : mouse.x
    }

    function applyAbsolute(mouse) {
        const extent = axis === "vertical" ? height : width
        const point = coordinate(mouse)
        const ratio = axis === "vertical"
            ? 1 - Math.max(0, Math.min(1, point / Math.max(1, extent)))
            : Math.max(0, Math.min(1, point / Math.max(1, extent)))
        emitValue(minimumValue + ratio * (maximumValue - minimumValue))
    }

    function applyDialPosition(mouse) {
        const centerX = width / 2
        const centerY = height / 2 - 5
        const dx = mouse.x - centerX
        const dy = mouse.y - centerY
        const angle = Math.max(-135, Math.min(135,
            Math.atan2(dx, -dy) * 180 / Math.PI))
        emitValue(minimumValue + ((angle + 135) / 270) *
                  (maximumValue - minimumValue))
    }

    onPressed: mouse => {
        if (!targetControl)
            return
        _startCoordinate = coordinate(mouse)
        _startValue = currentValue
        if (dialClickToPosition && shiftCentersDial &&
            (mouse.modifiers & Qt.ShiftModifier)) {
            emitValue(minimumValue + (maximumValue - minimumValue) * 0.5)
        } else if (!(mouse.modifiers & Qt.ShiftModifier)) {
            if (dialClickToPosition)
                applyDialPosition(mouse)
            else if (absolutePosition)
                applyAbsolute(mouse)
        }
        // Anchor relative movement at the value reached by the initial click.
        _startCoordinate = coordinate(mouse)
        _startValue = currentValue
        if (typeof targetControl.forceActiveFocus === "function")
            targetControl.forceActiveFocus()
        mouse.accepted = true
    }

    onPositionChanged: mouse => {
        if (!pressed || !targetControl)
            return
        if (absolutePosition && !(mouse.modifiers & Qt.ShiftModifier)) {
            applyAbsolute(mouse)
            return
        }

        const current = coordinate(mouse)
        const delta = axis === "vertical"
            ? _startCoordinate - current : current - _startCoordinate
        const fine = (mouse.modifiers & Qt.ShiftModifier) ? 0.1 : 1.0
        emitValue(_startValue + delta *
                  (maximumValue - minimumValue) /
                  Math.max(1, sensitivity) * fine)
    }

    onReleased: finishEditing()
    onCanceled: finishEditing()

    onDoubleClicked: {
        if (targetControl && typeof targetControl.resetRequested === "function") {
            currentValue = clampValue(resetValue)
            _editing = true
            sourceSyncTimer.restart()
            targetControl.resetRequested()
        } else {
            emitValue(resetValue)
        }
        finishEditing()
        resetRequested()
    }

    onWheel: event => {
        if (!targetControl)
            return
        const span = maximumValue - minimumValue
        const baseStep = targetControl.stepSize > 0
            ? Number(targetControl.stepSize) : span / 100
        const fine = (event.modifiers & Qt.ShiftModifier) ? 0.1 : 1.0
        const direction = event.angleDelta.y >= 0 ? 1 : -1
        const nextValue = clampValue(currentValue + direction * baseStep * fine)
        if (typeof targetControl.wheelEdited === "function") {
            emitValue(nextValue, false)
            targetControl.wheelEdited(nextValue)
        } else {
            emitValue(nextValue)
        }
        finishEditing()
        event.accepted = true
    }
}
