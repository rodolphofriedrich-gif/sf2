import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

EditableValueSlider {
    id: root
    required property var studio
    required property string parameter

    value: Number(studio.audioFxParameters[parameter] ?? from)
    onValueEdited: newValue => studio.setAudioFxParameter(parameter, newValue)
}
