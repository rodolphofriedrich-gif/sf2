import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property var theme
    required property var appWindow
    required property int selectedTrackIndex
    required property int selectedLayerIndex

    readonly property var selectedTrack: selectedTrackIndex >= 0 && selectedTrackIndex < studio.tracks.length
                                         ? studio.tracks[selectedTrackIndex] : null
    readonly property bool hasLayer: selectedTrack !== null && selectedLayerIndex >= 0 &&
                                     selectedLayerIndex < selectedTrack.layers.length
    readonly property var selectedLayer: hasLayer ? selectedTrack.layers[selectedLayerIndex] : ({})

    Flickable {
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: panels.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: StudioScrollBar { theme: root.theme }

        GridLayout {
            id: panels
            width: parent.width
            columns: root.width >= 1000 ? 2 : 1
            rowSpacing: 10
            columnSpacing: 10

            InstrumentEditorPanel {
                Layout.fillWidth: true
                studio: root.studio
                theme: root.theme
                appWindow: root.appWindow
                selectedTrackIndex: root.selectedTrackIndex
                selectedLayerIndex: root.selectedLayerIndex
                selectedTrack: root.selectedTrack
                selectedLayer: root.selectedLayer
                hasLayer: root.hasLayer
                activeModule: "Instrumento & Timbre"
            }
            EnvelopePanel {
                Layout.fillWidth: true
                studio: root.studio
                theme: root.theme
                appWindow: root.appWindow
                selectedTrackIndex: root.selectedTrackIndex
                selectedLayerIndex: root.selectedLayerIndex
                selectedTrack: root.selectedTrack
                selectedLayer: root.selectedLayer
                hasLayer: root.hasLayer
                activeModule: "Envelope · Amp ADSR"
            }
            FilterPanel {
                Layout.fillWidth: true
                studio: root.studio
                theme: root.theme
                appWindow: root.appWindow
                selectedTrackIndex: root.selectedTrackIndex
                selectedLayerIndex: root.selectedLayerIndex
                selectedTrack: root.selectedTrack
                selectedLayer: root.selectedLayer
                hasLayer: root.hasLayer
                activeModule: "Filtro · Low-Pass / Modulação"
            }
            LfoPanel {
                Layout.fillWidth: true
                studio: root.studio
                theme: root.theme
                appWindow: root.appWindow
                selectedTrackIndex: root.selectedTrackIndex
                selectedLayerIndex: root.selectedLayerIndex
                selectedTrack: root.selectedTrack
                selectedLayer: root.selectedLayer
                hasLayer: root.hasLayer
                activeModule: "LFO · Vibrato"
            }
        }
    }
}
