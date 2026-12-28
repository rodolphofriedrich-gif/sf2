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
    background: Rectangle {
        color: root.theme.surface
        radius: 8
        border.color: root.theme.line
        border.width: 1
    }
    contentItem: ColumnLayout {
        id: body
        spacing: 9
    }
}
