import QtQuick
import QtQuick.Controls

Item {
    id: root
    required property var studio
    property int midiChannel: 0
    property int startNote: 60
    property int keyGap: 2

    readonly property var whiteNotes: [0, 2, 4, 5, 7, 9, 11, 12, 14, 16, 17, 19, 21, 23, 24]
    readonly property var blackNotes: [1, 3, 6, 8, 10, 13, 15, 18, 20, 22]
    readonly property var blackAfterWhite: [0, 1, 3, 4, 5]
    readonly property real whiteKeyWidth: Math.max(1, (width - (whiteNotes.length - 1) * keyGap) / whiteNotes.length)

    implicitHeight: 92

    Repeater {
        model: root.whiteNotes
        delegate: Rectangle {
            required property int modelData
            required property int index
            property bool keyDown: false
            x: index * (root.whiteKeyWidth + root.keyGap)
            y: 0
            width: root.whiteKeyWidth
            height: root.height
            radius: 3
            color: keyDown ? "#D8BD83" : "#E8E6DF"
            border.color: "#777873"
            border.width: 1
            z: 1

            MouseArea {
                anchors.fill: parent
                onPressed: {
                    parent.keyDown = true
                    root.studio.noteOn(root.midiChannel, root.startNote + modelData, 100)
                }
                onReleased: {
                    parent.keyDown = false
                    root.studio.noteOff(root.midiChannel, root.startNote + modelData)
                }
                onCanceled: {
                    parent.keyDown = false
                    root.studio.noteOff(root.midiChannel, root.startNote + modelData)
                }
            }
        }
    }

    Repeater {
        model: root.blackNotes
        delegate: Rectangle {
            required property int modelData
            required property int index
            property bool keyDown: false
            x: (Math.floor(index / 5) * 7 + root.blackAfterWhite[index % 5] + 0.68) *
               (root.whiteKeyWidth + root.keyGap)
            y: 0
            width: root.whiteKeyWidth * 0.58
            height: root.height * 0.62
            radius: 3
            color: keyDown ? "#6B6251" : "#202326"
            border.color: "#08090A"
            border.width: 1
            z: 2

            MouseArea {
                anchors.fill: parent
                onPressed: {
                    parent.keyDown = true
                    root.studio.noteOn(root.midiChannel, root.startNote + modelData, 100)
                }
                onReleased: {
                    parent.keyDown = false
                    root.studio.noteOff(root.midiChannel, root.startNote + modelData)
                }
                onCanceled: {
                    parent.keyDown = false
                    root.studio.noteOff(root.midiChannel, root.startNote + modelData)
                }
            }
        }
    }
}
