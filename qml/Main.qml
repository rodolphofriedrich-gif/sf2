import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: window
    width: 1360
    height: 860
    minimumWidth: 1050
    minimumHeight: 700
    visible: true
    title: "FluidSynth Studio Linux"
    color: window.theme.background
    property QtObject theme: StudioTheme {}
    property var controller: studio

    property int currentPage: 0
    property int currentBank: 0
    property string selectedScene: ""
    property int currentPresetTrack: 0
    property string currentPresetSoundFont: ""
    property string sceneToDelete: ""
    property string sceneToRename: ""
    property string sceneToDuplicate: ""
    property var sceneNames: studio.scenes
    readonly property color panel: theme.surface
    readonly property color panelRaised: theme.surfaceRaised
    readonly property color line: theme.line
    readonly property color textMain: theme.textMain
    readonly property color textMuted: theme.textMuted
    readonly property color amber: theme.accent
    readonly property color accent: theme.accent
    readonly property color success: theme.success

    header: StudioHeader { studio: window.controller; theme: window.theme }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 13

        StudioNavigation {
            Layout.preferredWidth: 190
            Layout.fillHeight: true
            currentPage: window.currentPage
            theme: window.theme
            onPageSelected: page => window.currentPage = page
        }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 13
            background: Rectangle {
                color: window.theme.canvasBg
                radius: 12
                border.color: window.theme.canvasBorder
            }

            StackLayout {
                anchors.fill: parent
                currentIndex: window.currentPage

                MixerPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                SoundFontsPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                EffectsPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                TimbrePage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                ScenesPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                AudioMidiPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
                SettingsPage {
                    appWindow: window
                    studio: window.controller
                    theme: window.theme
                }
            }
        }
    }

    function openPresetDialog() {
        // Abre primeiro o seletor interno do aplicativo. O carregamento de
        // SoundFont fica exclusivamente no botão do próprio diálogo; assim,
        // o clique em "Atribuir instrumento" nunca é interceptado por um
        // QFileDialog nativo antes de a lista de presets aparecer.
        var selected = window.currentPresetSoundFont
        if (studio.soundFonts.indexOf(selected) < 0)
            selected = studio.activeSoundFont
        if (studio.soundFonts.indexOf(selected) < 0)
            selected = studio.soundFonts.length > 0 ? studio.soundFonts[0] : ""
        window.currentPresetSoundFont = selected
        Qt.callLater(function() { presetDialog.open() })
    }

    function openNewSceneDialog() { sceneDialog.open() }
    function openDeleteSceneDialog() { deleteSceneDialog.open() }
    function openRenameSceneDialog() { sceneRenameDialog.open() }
    function openDuplicateSceneDialog() { sceneDuplicateDialog.open() }
    function openAboutDialog() { aboutDialog.open() }

    Shortcut { sequence: "Ctrl+S"; onActivated: window.openNewSceneDialog() }
    Shortcut { sequence: "Ctrl+O"; onActivated: studio.chooseSoundFont() }
    Shortcut { sequence: "Ctrl+L"; onActivated: studio.engineRunning ? studio.stopEngine() : studio.startEngine() }
    Shortcut { sequence: "F5"; onActivated: studio.refreshMidiDevices() }
    Shortcut {
        sequence: "Delete"
        enabled: window.currentPage === 4 && window.selectedScene.length > 0 && !sceneDialog.visible && !deleteSceneDialog.visible && !sceneRenameDialog.visible && !sceneDuplicateDialog.visible
        onActivated: {
            window.sceneToDelete = window.selectedScene
            window.openDeleteSceneDialog()
        }
    }

    Connections {
        target: studio
        function onErrorOccurred(title, message) {
            errorDialog.title = title
            errorMessageLabel.text = message
            errorDialog.open()
        }
        function onTracksChanged() {
            if (studio.tracks.length > 0)
                window.currentPresetTrack = Math.max(0, Math.min(window.currentPresetTrack,
                                                                 studio.tracks.length - 1))
        }
    }

    DropArea {
        anchors.fill: parent
        z: 100
        onEntered: function(drag) { drag.accept(Qt.CopyAction) }
        onDropped: function(drop) {
            for (let i = 0; i < drop.urls.length; ++i) {
                const path = drop.urls[i].toLocalFile()
                if (/\.(sf2|sf3)$/i.test(path))
                    studio.loadSoundFont(path)
            }
            drop.acceptProposedAction()
        }
    }

    Dialog {
        id: errorDialog
        modal: true
        width: Math.min(window.width * 0.55, 480)
        title: "Erro"
        standardButtons: Dialog.Ok
        anchors.centerIn: parent
        contentItem: Label {
            id: errorMessageLabel
            color: window.textMain
            wrapMode: Text.WordWrap
        }
    }

    Dialog {
        id: aboutDialog
        modal: true
        width: Math.min(window.width * 0.62, 520)
        title: "Sobre o FluidSynth Studio Linux"
        standardButtons: Dialog.Ok
        anchors.centerIn: parent
        contentItem: ColumnLayout {
            spacing: 8
            Label { text: "FluidSynth Studio Linux 0.3.0"; color: window.textMain; font.pixelSize: 18; font.bold: true }
            Label {
                Layout.fillWidth: true
                text: "Workstation MIDI para instrumentos SoundFont, construída com Qt 6, QML e FluidSynth."
                color: window.textMuted
                wrapMode: Text.WordWrap
            }
            Label {
                Layout.fillWidth: true
                text: "Repositório: github.com/rodolphofriedrich-gif/sf2"
                color: window.accent
                wrapMode: Text.WrapAnywhere
            }
            Label {
                Layout.fillWidth: true
                text: "O aplicativo utiliza uma instância própria do FluidSynth e não substitui a biblioteca do sistema."
                color: window.textMuted
                wrapMode: Text.WordWrap
            }
        }
    }

    Dialog {
        id: deleteSceneDialog
        modal: true
        width: 360
        height: 150
        title: "Excluir cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onAccepted: {
            studio.deleteScene(window.sceneToDelete)
            if (window.selectedScene === window.sceneToDelete)
                window.selectedScene = ""
            window.sceneToDelete = ""
        }
        contentItem: Label {
            text: "Deseja excluir a cena '" + window.sceneToDelete + "'?"
            color: window.textMain
            wrapMode: Text.WordWrap
        }
    }

    Dialog {
        id: sceneRenameDialog
        modal: true
        title: "Renomear cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onOpened: sceneRenameField.text = window.sceneToRename
        onAccepted: {
            if (studio.renameScene(window.sceneToRename, sceneRenameField.text) &&
                window.selectedScene === window.sceneToRename)
                window.selectedScene = sceneRenameField.text.trim()
            window.sceneToRename = ""
            sceneRenameField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Novo nome"; color: window.textMain }
            TextField {
                id: sceneRenameField
                Layout.fillWidth: true
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneRenameDialog.accept()
            }
        }
    }

    Dialog {
        id: sceneDuplicateDialog
        modal: true
        title: "Duplicar cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onOpened: sceneDuplicateField.text = window.sceneToDuplicate + "_copia"
        onAccepted: {
            studio.duplicateScene(window.sceneToDuplicate, sceneDuplicateField.text)
            window.sceneToDuplicate = ""
            sceneDuplicateField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Nome da cópia"; color: window.textMain }
            TextField {
                id: sceneDuplicateField
                Layout.fillWidth: true
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneDuplicateDialog.accept()
            }
        }
    }

    Dialog {
        id: presetDialog
        modal: true
        title: "Selecionar preset — faixa " + (window.currentPresetTrack + 1)
        standardButtons: Dialog.Close
        anchors.centerIn: parent
        width: Math.min(window.width * 0.72, 620)
        height: Math.min(window.height * 0.78, 640)
        onOpened: {
            if (studio.soundFonts.indexOf(window.currentPresetSoundFont) < 0)
                window.currentPresetSoundFont = studio.activeSoundFont.length > 0
                    ? studio.activeSoundFont
                    : (studio.soundFonts.length > 0 ? studio.soundFonts[0] : "")
        }
        contentItem: ColumnLayout {
            spacing: 8
            Label {
                text: "Faixa de destino: " + (window.currentPresetTrack + 1)
                color: window.accent
                Layout.fillWidth: true
            }
            RowLayout {
                Layout.fillWidth: true
                ComboBox {
                    id: presetSoundFontSelector
                    Layout.fillWidth: true
                    model: studio.soundFonts
                    currentIndex: Math.max(0, studio.soundFonts.indexOf(window.currentPresetSoundFont))
                    onActivated: window.currentPresetSoundFont = currentText
                }
                Button {
                    text: "Carregar SF2/SF3"
                    onClicked: {
                        studio.chooseSoundFont()
                        if (studio.soundFonts.length > 0)
                            window.currentPresetSoundFont = studio.activeSoundFont
                    }
                    palette.buttonText: window.theme.textStrong
                    background: Rectangle {
                        color: window.theme.buttonBg
                        radius: 6
                        border.color: window.theme.buttonBorder
                    }
                }
            }
            Label {
                Layout.fillWidth: true
                visible: studio.soundFonts.length === 0
                text: "Carregue um SoundFont para exibir os instrumentos disponíveis."
                color: window.textMuted
                wrapMode: Text.WordWrap
            }
            ListView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                model: studio.presetsForSoundFont(window.currentPresetSoundFont)
                delegate: Button {
                    required property string modelData
                    required property int index
                    width: ListView.view.width
                    text: modelData
                    font.pixelSize: 11
                    contentItem: Text {
                        text: parent.text
                        font: parent.font
                        color: parent.palette.buttonText
                        horizontalAlignment: Text.AlignLeft
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                    }
                    onClicked: {
                        studio.selectPreset(window.currentPresetTrack, window.currentPresetSoundFont, index)
                        presetDialog.close()
                    }
                    palette.buttonText: window.textMain
                    background: Rectangle {
                        color: parent.down ? window.theme.accentSoft : window.panelRaised
                        radius: 5
                        border.color: window.line
                    }
                }
            }
        }
    }

    Dialog {
        id: sceneDialog
        modal: true
        title: "Salvar nova cena"
        standardButtons: Dialog.Ok | Dialog.Cancel
        anchors.centerIn: parent
        onAccepted: {
            studio.saveScene(sceneNameField.text)
            sceneNameField.clear()
        }
        contentItem: ColumnLayout {
            implicitWidth: 320
            Label { text: "Nome da cena"; color: window.textMain }
            TextField {
                id: sceneNameField
                Layout.fillWidth: true
                placeholderText: "Ex.: Piano e cordas"
                maximumLength: 64
                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9 _-]{0,64}/ }
                onAccepted: sceneDialog.accept()
            }
        }
    }
}
