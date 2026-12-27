import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: root
    required property var theme
    property string title: ""
    property string summary: ""
    property bool expanded: false
    signal toggleRequested()
    default property alias sectionItems: body.data

    padding: 9
    implicitHeight: sectionLayout.implicitHeight + topPadding + bottomPadding
    background: Rectangle {
        color: root.theme.surface
        radius: 8
        border.color: root.expanded ? root.theme.accentBorder : root.theme.line
    }

    ColumnLayout {
        id: sectionLayout
        anchors.fill: parent
        spacing: root.expanded ? 8 : 0

        Button {
            Layout.fillWidth: true
            Layout.preferredHeight: 36
            padding: 2
            onClicked: root.toggleRequested()
            palette.buttonText: root.theme.textMain
            contentItem: RowLayout {
                spacing: 7
                Label {
                    text: root.expanded ? "▾" : "▸"
                    color: root.theme.accent
                    font.pixelSize: 15
                }
                Label {
                    text: root.title
                    color: root.theme.textMain
                    font.pixelSize: 11
                    font.bold: true
                    Layout.fillWidth: true
                }
                Label {
                    text: root.summary
                    color: root.theme.textMuted
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    Layout.maximumWidth: 155
                    horizontalAlignment: Text.AlignRight
                }
            }
            background: Rectangle {
                color: parent.hovered ? root.theme.surfaceRaised : "transparent"
                radius: 5
                border.color: parent.visualFocus ? root.theme.accent : "transparent"
                border.width: parent.visualFocus ? 1 : 0
            }
        }

        ColumnLayout {
            id: body
            visible: root.expanded
            Layout.fillWidth: true
            spacing: 8
        }
    }
}
