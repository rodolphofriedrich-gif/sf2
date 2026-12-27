import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Frame {
    id: root
    required property var theme
    property string title: ""
    property string summary: ""
    property string moduleId: ""
    property string activeModule: ""
    readonly property bool expanded: activeModule === moduleId
    signal sectionToggled(string moduleId)
    default property alias sectionItems: body.data

    padding: 10
    implicitHeight: body.implicitHeight + topPadding + bottomPadding
    background: Rectangle {
        color: root.theme.surface
        radius: 8
        border.color: root.theme.accentBorder
        border.width: 1
    }

    ColumnLayout {
        id: body
        anchors.fill: parent
        spacing: 9
    }
}
