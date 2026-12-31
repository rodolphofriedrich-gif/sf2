import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

EditableValueSlider {
    id: root
    required property var studio
    required property string parameter
    required property string caption
    property real from: 0
    property real to: 1
    property real stepSize: 0.01
    property int decimals: 1
    required property var theme

    value: Number(studio.audioFxParameters[parameter] ?? from)
    onValueEdited: newValue => studio.setAudioFxParameter(parameter, newValue)
}
