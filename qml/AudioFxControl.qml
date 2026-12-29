import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property string parameter
    required property string caption
    property real from: 0
    property real to: 1
    property real stepSize: 0.01
    property int decimals: 1

    implicitHeight: 54
    Layout.fillWidth: true
    Layout.minimumHeight: 54
    Layout.preferredHeight: 54

    RowLayout {
        anchors.fill: parent
        spacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Label { text: root.caption; color: "#AEB5C5"; font.pixelSize: 12 }
            Slider {
                id: slider
                Layout.fillWidth: true
                Layout.preferredHeight: 18
                implicitHeight: 18
                from: root.from
                to: root.to
                stepSize: root.stepSize
                Binding {
                    target: slider
                    property: "value"
                    value: Number(root.studio.audioFxParameters[root.parameter] ?? root.from)
                    when: !slider.pressed
                }
                onMoved: root.studio.setAudioFxParameter(root.parameter, value)
            }
        }
        Label {
            Layout.preferredWidth: 54
            Layout.alignment: Qt.AlignVCenter
            horizontalAlignment: Text.AlignRight
            text: Number(root.studio.audioFxParameters[root.parameter] ?? root.from).toFixed(root.decimals)
            color: "#E6EAF2"
            font.pixelSize: 12
            font.family: "monospace"
        }
    }
}
