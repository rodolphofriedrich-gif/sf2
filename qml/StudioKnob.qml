import QtQuick
import QtQuick.Controls

Dial {
    id: control
    property string caption: ""
    property string suffix: ""
    property real resetValue: 50
    signal resetRequested()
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
            anchors.verticalCenterOffset: -6
            width: Math.min(parent.width, parent.height - 14)
            height: width
            radius: width / 2
            color: "#151719"
            border.color: "#777873"
            border.width: 2
        }
        Rectangle {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -6
            width: Math.min(parent.width, parent.height - 24)
            height: width
            radius: width / 2
            color: "#2B2D2F"
            border.color: "#555753"
            border.width: 1
        }
        Rectangle {
            width: 3
            height: Math.max(15, Math.min(24, parent.height * 0.25))
            radius: 2
            color: "#D6A34A"
            x: parent.width / 2 - width / 2
            y: parent.height / 2 - height - 6
            rotation: -135 + ((control.value - control.from) / (control.to - control.from)) * 270
            transformOrigin: Item.Bottom
        }
    }

    handle: Item { width: 1; height: 1; visible: false }

    property int pendingTapCount: 0

    // Contagem explícita de dois toques curtos: não depende do gesto
    // doubleTapped do estilo nativo do Dial, que pode ser consumido pelo
    // controle interno em algumas combinações de Qt/desktop.
    Timer {
        id: tapResetTimer
        interval: 450
        repeat: false
        onTriggered: control.pendingTapCount = 0
    }

    TapHandler {
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: {
            if (control.pendingTapCount === 1 && tapResetTimer.running) {
                tapResetTimer.stop()
                control.pendingTapCount = 0
                // Não atribuir diretamente a value: isso removeria o binding
                // com o estado real do controlador/backend.
                control.resetRequested()
            } else {
                control.pendingTapCount = 1
                tapResetTimer.restart()
            }
        }
    }

    Label {
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        text: control.caption + (control.suffix.length ? "  " + control.suffix : "")
        color: "#B7B4AA"
        font.pixelSize: 10
    }
}