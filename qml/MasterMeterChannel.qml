import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

RowLayout {
    id: root
    required property string channel
    required property real peakDb
    required property real rmsDb
    required property var theme
    spacing: 4

    Label {
        text: root.channel
        color: root.theme.textMuted
        font.pixelSize: 8
        font.bold: true
    }
    Rectangle {
        Layout.fillWidth: true
        height: 6
        radius: 2
        color: root.theme.surfaceRaised
        clip: true
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, (root.peakDb + 60) / 60))
            height: parent.height
            radius: 2
            color: root.peakDb >= 0 ? root.theme.danger :
                   (root.peakDb > -6 ? root.theme.warning : root.theme.success)
        }
    }
    Label {
        text: (root.peakDb <= -99 ? "−∞" : root.peakDb.toFixed(0)) + "/" +
              (root.rmsDb <= -99 ? "−∞" : root.rmsDb.toFixed(0))
        color: root.theme.textMain
        font.pixelSize: 8
        font.family: root.theme.technicalFont
        Layout.preferredWidth: 48
        horizontalAlignment: Text.AlignRight
    }
}
