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
    color: "#0B0F17"

    property int currentPage: 0
    property int currentBank: 0
    property string selectedScene: "Inicial"
    property int currentPresetChannel: 0
    property string currentPresetSoundFont: ""
    property string sceneToDelete: ""
    property var sceneNames: studio.scenes
    readonly property color panel: "#121826"
    readonly property color panelRaised: "#1A2234"
    readonly property color line: "#2A3548"
    readonly property color textMain: "#edf1ff"
    readonly property color textMuted: "#a3b2d9"
    readonly property color amber: "#F59E0B"
    readonly property color accent: "#38BDF8"
    readonly property color success: "#10B981"

    header: ToolBar {
        implicitHeight: 70
        background: Rectangle { color: "#0B0F17" }
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 20
            anchors.rightMargin: 20
            spacing: 12
            Label {
                text: "FLUIDSYNTH"
                color: window.textMain
                font.pixelSize: 17
                font.bold: true
            }
            Label { text: "STUDIO"; color: "#AAB6C8"; font.pixelSize: 15; font.weight: Font.Light; font.family: "Inter" }
            Label { text: "LINUX"; color: window.accent; font.pixelSize: 8; font.bold: true; padding: 5; background: Rectangle { color: "#14283A"; radius: 5; border.color: "#28516A" } }
            Item { Layout.fillWidth: true }
            Label {
                text: "001 | 1 | 000     4/4     120 BPM"
                color: window.textMain
                font.pixelSize: 13
                font.family: "JetBrains Mono"
                padding: 11
                background: Rectangle { color: "#121826"; radius: 8; border.color: window.line }
            }
            Item { Layout.fillWidth: true }
            Label {
                text: "●  " + studio.status
                color: studio.engineRunning ? window.success : window.textMuted
                font.pixelSize: 10
            }
            Button {
                text: studio.engineRunning ? "■" : "▶"
                font.pixelSize: 19
                Layout.preferredWidth: 46
                onClicked: studio.engineRunning ? studio.stopEngine() : studio.startEngine()
                palette.buttonText: "#ffffff"
                background: Rectangle { color: window.panel; radius: 8; border.color: window.line }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.margins: 15
        spacing: 13

        Frame {
            Layout.preferredWidth: 190
            Layout.fillHeight: true
            padding: 11
            background: Rectangle { color: window.panel; radius: 12; border.color: "#263447" }
            ColumnLayout {
                anchors.fill: parent
                spacing: 7
                Label {
                    text: "ESTÚDIO"
                    color: "#8795bd"
                    font.pixelSize: 10
                    font.bold: true
                    Layout.bottomMargin: 8
                }
                Repeater {
                    model: [
                        {name:"Mixer MIDI", glyph:"▥"},
                        {name:"SoundFonts", glyph:"♫"},
                        {name:"Efeitos", glyph:"◉"},
                        {name:"Edição de timbre", glyph:"◌"},
                        {name:"Cenas", glyph:"▣"},
                        {name:"Áudio e MIDI", glyph:"⌁"},
                        {name:"Configurações", glyph:"⚙"}
                    ]
                    delegate: Button {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        Layout.preferredHeight: 43
                        text: modelData.glyph + "    " + modelData.name
                        font.pixelSize: 12
                        horizontalPadding: 9
                        onClicked: window.currentPage = index
                        palette.buttonText: window.currentPage === index ? "#ffffff" : "#d4def8"
                        background: Rectangle {
                            radius: 7
                            color: window.currentPage === index ? "#172536" : "transparent"
                            border.color: "transparent"
                            Rectangle {
                                width: 3
                                radius: 2
                                anchors.left: parent.left
                                anchors.top: parent.top
                                anchors.bottom: parent.bottom
                                color: window.currentPage === index ? "#38BDF8" : "transparent"
                            }
                        }
                    }
                }
                Item { Layout.fillHeight: true }
                Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                Label {
                    text: "TEMA AZUL • PADRÃO DE ESTÚDIO\nVersão 0.2 · Em desenvolvimento"
                    color: "#7887b2"
                    font.pixelSize: 9
                    lineHeight: 1.3
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
            }
        }

        Frame {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 13
            background: Rectangle { color: "#0E141F"; radius: 12; border.color: "#2A3548" }

            StackLayout {
                anchors.fill: parent
                currentIndex: window.currentPage

                // 0 — Mixer MIDI
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 10
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "MIXER MIDI"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Label { text: "16 canais"; color: window.textMuted; font.pixelSize: 11 }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "Canais 1–8"
                                checkable: true
                                checked: window.currentBank === 0
                                onClicked: window.currentBank = 0
                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#16445A" : window.panel; border.color: window.line }
                            }
                            Button {
                                text: "Canais 9–16"
                                checkable: true
                                checked: window.currentBank === 1
                                onClicked: window.currentBank = 1
                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                background: Rectangle { radius: 7; color: parent.checked ? "#16445A" : window.panel; border.color: window.line }
                            }
                        }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            spacing: 6
                            Repeater {
                                model: 8
                                delegate: Frame {
                                    id: strip
                                    required property int index
                                    property int channelNumber: index + window.currentBank * 8 + 1
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    Layout.minimumWidth: 72
                                    padding: 5
                                    background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        spacing: 6
                                        Label {
                                            text: "CH " + strip.channelNumber
                                            color: window.textMain
                                            font.pixelSize: 11
                                            font.bold: true
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        StudioKnob {
                                            Layout.alignment: Qt.AlignHCenter
                                            Layout.preferredWidth: 60
                                            Layout.preferredHeight: 68
                                            caption: "PAN"
                                            value: studio.channels[strip.channelNumber - 1].pan * 100
                                            onMoved: studio.setChannelPan(strip.channelNumber - 1, value / 100.0)
                                        }
                                        Button {
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 38
                                            text: studio.channels[strip.channelNumber - 1].preset.length
                                                  ? studio.channels[strip.channelNumber - 1].preset
                                                  : "Atribuir instrumento"
                                            font.pixelSize: 9
                                            onClicked: {
                                                window.currentPresetChannel = strip.channelNumber - 1
                                                window.currentPresetSoundFont =
                                                    studio.channels[strip.channelNumber - 1].soundFont.length
                                                        ? studio.channels[strip.channelNumber - 1].soundFont
                                                        : studio.activeSoundFont
                                                presetDialog.open()
                                            }
                                            palette.buttonText: window.textMain
                                            background: Rectangle { color: window.panelRaised; radius: 6; border.color: "#3B5269" }
                                        }
                                        Label {
                                            text: studio.channels[strip.channelNumber - 1].soundFont
                                            color: "#9AAABD"
                                            font.pixelSize: 8
                                            elide: Text.ElideMiddle
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                        Repeater {
                                            model: studio.channels[strip.channelNumber - 1].layers
                                            delegate: RowLayout {
                                                required property var modelData
                                                required property int index
                                                Layout.fillWidth: true
                                                spacing: 2
                                                Label {
                                                    text: modelData.preset
                                                    color: "#D7E3F2"
                                                    font.pixelSize: 8
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                                ToolButton {
                                                    text: "×"
                                                    padding: 1
                                                    onClicked: studio.removeChannelLayer(strip.channelNumber - 1, index)
                                                }
                                            }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 3
                                            Button {
                                                Layout.fillWidth: true
                                                text: "M"
                                                checkable: true
                                                checked: studio.channels[strip.channelNumber - 1].muted
                                                font.pixelSize: 10
                                                onClicked: studio.setChannelMute(strip.channelNumber - 1, checked)
                                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                                background: Rectangle { radius: 5; color: parent.checked ? "#4A202A" : "#1A2234"; border.color: parent.checked ? "#D36B7C" : window.line }
                                            }
                                            Button {
                                                Layout.fillWidth: true
                                                text: "S"
                                                checkable: true
                                                checked: studio.channels[strip.channelNumber - 1].solo
                                                font.pixelSize: 10
                                                onClicked: studio.setChannelSolo(strip.channelNumber - 1, checked)
                                                palette.buttonText: checked ? "#ffffff" : window.textMuted
                                                background: Rectangle { radius: 5; color: parent.checked ? "#5A3A0B" : "#1A2234"; border.color: parent.checked ? window.amber : window.line }
                                            }
                                        }
                                        Label { text: "VOLUME"; color: "#9AAABD"; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }
                                        StudioFader {
                                            id: channelFader
                                            Layout.fillHeight: true
                                            Layout.alignment: Qt.AlignHCenter
                                            compact: true
                                            value: studio.channels[strip.channelNumber - 1].volume * 127
                                            onMoved: studio.setChannelVolume(strip.channelNumber - 1, value / 127.0)
                                        }
                                        Label { text: Math.round(studio.channels[strip.channelNumber - 1].volume * 127); color: window.textMain; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                                        Label { text: String(strip.channelNumber); color: window.textMuted; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                                    }
                                }
                            }
                            Frame {
                                Layout.preferredWidth: 82
                                Layout.fillHeight: true
                                padding: 5
                                background: Rectangle { color: "#121826"; radius: 9; border.color: "#F59E0B" }
                                ColumnLayout {
                                    anchors.fill: parent
                                    Label { text: "MASTER"; color: "#fff0cc"; font.pixelSize: 10; font.bold: true; Layout.alignment: Qt.AlignHCenter }
                                    Item { Layout.fillHeight: true }
                                    StudioFader {
                                        id: masterFader
                                        Layout.fillHeight: true
                                        Layout.alignment: Qt.AlignHCenter
                                        compact: true
                                        value: studio.masterVolume * 127
                                        onMoved: studio.setMasterVolume(value / 127.0)
                                    }
                                    Label { text: Math.round(masterFader.value); color: "#fff0cc"; font.pixelSize: 10; Layout.alignment: Qt.AlignHCenter }
                                    Label { text: "SAÍDA"; color: "#fff0cc"; font.pixelSize: 8; Layout.alignment: Qt.AlignHCenter }
                                }
                            }
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            Label { text: "REVERB     CHORUS     DELAY"; color: window.textMuted; font.pixelSize: 10 }
                            Item { Layout.fillWidth: true }
                            Label { text: "Mute múltiplo • Solo exclusivo • Camadas por canal"; color: window.textMuted; font.pixelSize: 9 }
                        }
                    }
                }

                // 1 — SoundFonts
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        RowLayout {
                            Label { text: "BIBLIOTECA SOUNDFONT"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Button { text: "+  Adicionar SF2/SF3"; onClicked: studio.chooseSoundFont(); palette.buttonText: "#ffffff"; background: Rectangle { color: "#16445A"; radius: 7; border.color: "#38BDF8" } }
                        }
                        Label { text: "Gerencie arquivos, bancos e instrumentos disponíveis no estúdio."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Frame {
                                Layout.fillWidth: true
                                Layout.fillHeight: true
                                background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                ColumnLayout {
                                    anchors.fill: parent
                                    Label { text: "SoundFonts instalados"; color: window.textMain; font.pixelSize: 14; font.bold: true }
                                    TextField {
                                        Layout.fillWidth: true
                                        placeholderText: "Buscar SoundFont..."
                                        color: window.textMain
                                        placeholderTextColor: "#9AAABD"
                                        background: Rectangle { color: "#0B1019"; radius: 6; border.color: window.line }
                                    }
                                    Label {
                                        text: studio.soundFonts.length === 0
                                              ? "Nenhum SoundFont carregado. Use Adicionar SF2/SF3 para carregar um arquivo."
                                              : "Carregados nesta sessão"
                                        color: window.textMuted
                                        font.pixelSize: 10
                                        Layout.fillWidth: true
                                    }
                                    ListView {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        model: studio.soundFonts
                                        delegate: Rectangle {
                                            required property string modelData
                                            required property int index
                                            width: ListView.view.width
                                            height: 42
                                            radius: 6
                                            color: studio.activeSoundFont === modelData ? "#172536" : "transparent"
                                            border.color: studio.activeSoundFont === modelData ? "#F59E0B" : "transparent"
                                            RowLayout {
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                Label {
                                                    text: modelData
                                                    color: window.textMain
                                                    elide: Text.ElideMiddle
                                                    Layout.fillWidth: true
                                                }
                                                Label {
                                                    text: studio.activeSoundFont === modelData ? "ATIVO" : "ATIVAR"
                                                    color: "#F59E0B"
                                                    font.pixelSize: 9
                                                }
                                            }
                                            MouseArea {
                                                anchors.fill: parent
                                                onClicked: {
                                                studio.activateSoundFont(modelData)
                                                window.currentPresetSoundFont = modelData
                                            }
                                            }
                                        }
                                    }
                                }
                            }
                            Frame {
                                Layout.preferredWidth: 310
                                Layout.fillHeight: true
                                background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                ColumnLayout {
                                    anchors.fill: parent
                                    Label { text: "PRESETS"; color: window.textMain; font.pixelSize: 14; font.bold: true }
                                    Label {
                                        text: window.currentPresetSoundFont.length
                                              ? window.currentPresetSoundFont
                                              : (studio.activeSoundFont.length ? studio.activeSoundFont : "Nenhum SoundFont ativo")
                                        color: window.textMuted
                                        wrapMode: Text.WordWrap
                                        Layout.fillWidth: true
                                    }
                                    ComboBox {
                                        id: presetTargetChannel
                                        Layout.fillWidth: true
                                        model: ["Canal MIDI 1", "Canal MIDI 2", "Canal MIDI 3", "Canal MIDI 4",
                                                "Canal MIDI 5", "Canal MIDI 6", "Canal MIDI 7", "Canal MIDI 8",
                                                "Canal MIDI 9", "Canal MIDI 10", "Canal MIDI 11", "Canal MIDI 12",
                                                "Canal MIDI 13", "Canal MIDI 14", "Canal MIDI 15", "Canal MIDI 16"]
                                        currentIndex: window.currentPresetChannel
                                        onActivated: window.currentPresetChannel = currentIndex
                                    }
                                    ListView {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        clip: true
                                        model: studio.presetsForSoundFont(window.currentPresetSoundFont.length
                                                                          ? window.currentPresetSoundFont
                                                                          : studio.activeSoundFont)
                                        delegate: Button {
                                            required property string modelData
                                            required property int index
                                            width: ListView.view.width
                                            text: modelData
                                            font.pixelSize: 10
                                            contentItem: Text {
                                                text: parent.text
                                                font: parent.font
                                                color: parent.palette.buttonText
                                                horizontalAlignment: Text.AlignLeft
                                                verticalAlignment: Text.AlignVCenter
                                                elide: Text.ElideRight
                                            }
                                            onClicked: {
                                                studio.selectPreset(window.currentPresetChannel,
                                                                     window.currentPresetSoundFont.length
                                                                         ? window.currentPresetSoundFont
                                                                         : studio.activeSoundFont,
                                                                     index)
                                            }
                                            palette.buttonText: window.textMain
                                            background: Rectangle {
                                                color: parent.down ? "#16445A" : window.panelRaised
                                                radius: 5
                                                border.color: window.line
                                            }
                                        }
                                    }
                                    Label {
                                        text: "Canal de destino: " + (window.currentPresetChannel + 1)
                                        color: "#F59E0B"
                                        font.pixelSize: 10
                                    }
                                }
                            }
                        }
                    }
                }

                // 2 — Efeitos
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Label { text: "PROCESSAMENTO DE ÁUDIO"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                        Label { text: "Controles de efeitos com o mesmo padrão de potenciômetros do mixer."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            rowSpacing: 12
                            columnSpacing: 12
                            Repeater {
                                model: ["REVERB", "CHORUS", "DELAY", "COMPRESSOR"]
                                delegate: Frame {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 245
                                    background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        RowLayout {
                                            Label { text: modelData; color: window.textMain; font.pixelSize: 13; font.bold: true }
                                            Item { Layout.fillWidth: true }
                                            Switch {
                                                checked: modelData === "REVERB" ? studio.reverbEnabled :
                                                         modelData === "CHORUS" ? studio.chorusEnabled : false
                                                enabled: modelData === "REVERB" || modelData === "CHORUS"
                                                onToggled: {
                                                    if (modelData === "REVERB")
                                                        studio.setEffects(checked, studio.chorusEnabled)
                                                    else if (modelData === "CHORUS")
                                                        studio.setEffects(studio.reverbEnabled, checked)
                                                }
                                            }
                                        }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            spacing: 18
                                            Repeater {
                                                model: modelData === "REVERB" ? ["Room", "Damping", "Width", "Level"] :
                                                       modelData === "CHORUS" ? ["Voices", "Level", "Speed", "Depth"] :
                                                       modelData === "DELAY" ? ["Time", "Feedback", "Mix"] : ["Threshold", "Ratio", "Attack"]
                                                delegate: StudioKnob {
                                                    required property string modelData
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    caption: modelData
                                                    value: 50
                                                    enabled: false
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Label { text: "Os parâmetros serão habilitados após a integração com o FluidSynth."; color: "#F59E0B"; font.pixelSize: 10 }
                    }
                }

                // 3 — Edição de timbre
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        RowLayout {
                            Label { text: "EDIÇÃO DE TIMBRE"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Label { text: "PAINEL DE SÍNTESE"; color: "#F59E0B"; font.pixelSize: 10 }
                        }
                        Label { text: "Painel inspirado em sintetizadores analógicos, com controles táteis e leitura clara."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 4
                            rowSpacing: 10
                            columnSpacing: 10
                            Repeater {
                                model: [
                                    {section:"OSCILLATOR", knobs:["Octave","Tune","Fine","Pulse"]},
                                    {section:"FILTER", knobs:["Cutoff","Resonance","Key Track","Drive"]},
                                    {section:"ENVELOPE", knobs:["Attack","Decay","Sustain","Release"]},
                                    {section:"MODULATION", knobs:["Rate","Depth","Delay","Mix"]}
                                ]
                                delegate: Frame {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        Label { text: modelData.section; color: "#B8D5E8"; font.pixelSize: 11; font.bold: true }
                                        GridLayout {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            columns: 2
                                            Repeater {
                                                model: modelData.knobs
                                                delegate: StudioKnob {
                                                    required property string modelData
                                                    Layout.fillWidth: true
                                                    Layout.fillHeight: true
                                                    caption: modelData
                                                    value: 50
                                                    enabled: false
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Label { text: "A disponibilidade de cada parâmetro dependerá do instrumento e dos recursos reais do motor."; color: "#F59E0B"; font.pixelSize: 10 }
                    }
                }

                // 4 — Cenas
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        RowLayout {
                            Label { text: "CENAS"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                            Item { Layout.fillWidth: true }
                            Button {
                                text: "+ Nova cena"
                                onClicked: sceneDialog.open()
                                palette.buttonText: "#ffffff"
                                background: Rectangle { color: "#16445A"; radius: 7; border.color: "#38BDF8" }
                            }
                        }
                        Label { text: "Salve e recupere configurações completas do estúdio, seguindo o conceito de cenas do bs-16i."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        GridLayout {
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            columns: 3
                            Repeater {
                                model: window.sceneNames
                                delegate: Frame {
                                    required property string modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 190
                                    background: Rectangle {
                                        color: window.selectedScene === modelData ? "#172536" : window.panel
                                        radius: 9
                                        border.color: window.selectedScene === modelData ? "#F59E0B" : window.line
                                    }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        Label { text: "▣"; color: "#F59E0B"; font.pixelSize: 24 }
                                        Label { text: modelData; color: window.textMain; font.pixelSize: 15; font.bold: true }
                                        Label { text: "Cena salva • " + modelData; color: window.textMuted; font.pixelSize: 10 }
                                        Item { Layout.fillHeight: true }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            Button {
                                                text: window.selectedScene === modelData ? "✓ Ativa" : "Carregar"
                                                Layout.fillWidth: true
                                                onClicked: {
                                                    if (studio.loadScene(modelData))
                                                        window.selectedScene = modelData
                                                }
                                                palette.buttonText: "#ffffff"
                                                background: Rectangle { color: "#16445A"; radius: 6; border.color: "#38BDF8" }
                                            }
                                            Button {
                                                text: "Excluir"
                                                onClicked: {
                                                    window.sceneToDelete = modelData
                                                    deleteSceneDialog.open()
                                                }
                                                palette.buttonText: "#f2c4ce"
                                                background: Rectangle { color: "#48263d"; radius: 6; border.color: "#8b3d54" }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        Label { text: "Persistência local: camadas, presets, volume, panorama, mute, solo, Reverb e Chorus. SoundFonts precisam estar carregados para restaurar as camadas."; color: "#F59E0B"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                    }
                }

                // 5 — Áudio e MIDI
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Label { text: "ÁUDIO E MIDI"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                        Label { text: "Dispositivos e parâmetros de desempenho do aplicativo."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        GridLayout {
                            Layout.fillWidth: true
                            columns: 2
                            columnSpacing: 14
                            rowSpacing: 12
                            Repeater {
                                model: [
                                    {title:"Sistema de áudio", detail:"PipeWire / PulseAudio / ALSA"},
                                    {title:"Dispositivo de saída", detail:"Dispositivo detectado pelo sistema"},
                                    {title:"Entrada MIDI", detail:"ALSA Sequencer · conexão automática"},
                                    {title:"Taxa de amostragem", detail:"44100 Hz / 48000 Hz"},
                                    {title:"Tamanho do buffer", detail:"128 / 256 / 512 / 1024"},
                                    {title:"Polifonia", detail:"Limite de vozes do sintetizador"}
                                ]
                                delegate: Frame {
                                    required property var modelData
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 112
                                    background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                                    ColumnLayout {
                                        anchors.fill: parent
                                        Label { text: modelData.title; color: window.textMain; font.pixelSize: 12; font.bold: true }
                                        Label { text: modelData.detail; color: window.textMuted; font.pixelSize: 10 }
                                        Item { Layout.fillHeight: true }
                                        Label {
                                            text: modelData.title === "Entrada MIDI"
                                                  ? (studio.midiInputRunning ? "Driver ativo" : "Motor desligado")
                                                  : "Configuração não integrada"
                                            color: modelData.title === "Entrada MIDI" && studio.midiInputRunning
                                                   ? window.success : "#F59E0B"
                                            font.pixelSize: 9
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // 6 — Configurações
                Item {
                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 12
                        Label { text: "CONFIGURAÇÕES"; color: window.textMain; font.pixelSize: 19; font.bold: true }
                        Label { text: "Preferências gerais e comportamento do FluidSynth Studio."; color: window.textMuted; font.pixelSize: 12 }
                        Rectangle { Layout.fillWidth: true; height: 1; color: "#263447" }
                        Frame {
                            Layout.fillWidth: true
                            background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                            ColumnLayout {
                                anchors.fill: parent
                                Label { text: "INTERFACE"; color: "#B8D5E8"; font.pixelSize: 11; font.bold: true }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "Tema visual"; color: window.textMain; Layout.fillWidth: true }
                                    Label { text: "Azul escuro • padrão de estúdio"; color: window.textMuted }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label { text: "Idioma"; color: window.textMain; Layout.fillWidth: true }
                                    Label { text: "Português (Brasil)"; color: window.textMuted }
                                }
                            }
                        }
                        Frame {
                            Layout.fillWidth: true
                            background: Rectangle { color: window.panel; radius: 9; border.color: window.line }
                            ColumnLayout {
                                anchors.fill: parent
                                Label { text: "MOTOR FLUIDSYNTH"; color: "#B8D5E8"; font.pixelSize: 11; font.bold: true }
                                Label {
                                    text: "A integração utilizará a biblioteca instalada no sistema. O aplicativo manterá suas configurações isoladas e não substituirá o FluidSynth, Qsynth ou REAPER."
                                    color: window.textMuted
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                        }
                        Item { Layout.fillHeight: true }
                        Label { text: "As preferências serão persistidas localmente quando a camada de configurações estiver implementada."; color: "#F59E0B"; font.pixelSize: 10; wrapMode: Text.WordWrap }
                    }
                }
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
        id: presetDialog
        modal: true
        title: "Selecionar preset — canal " + (window.currentPresetChannel + 1)
        standardButtons: Dialog.Close
        anchors.centerIn: parent
        width: Math.min(window.width * 0.72, 620)
        height: Math.min(window.height * 0.78, 640)
        contentItem: ColumnLayout {
            spacing: 8
            Label {
                text: "Canal de destino: " + (window.currentPresetChannel + 1)
                color: "#F59E0B"
                Layout.fillWidth: true
            }
            ComboBox {
                id: presetSoundFontSelector
                Layout.fillWidth: true
                model: studio.soundFonts
                currentIndex: Math.max(0, studio.soundFonts.indexOf(window.currentPresetSoundFont))
                onActivated: window.currentPresetSoundFont = currentText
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
                        studio.selectPreset(window.currentPresetChannel, window.currentPresetSoundFont, index)
                        presetDialog.close()
                    }
                    palette.buttonText: window.textMain
                    background: Rectangle {
                        color: parent.down ? "#16445A" : window.panelRaised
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
                onAccepted: sceneDialog.accept()
            }
        }
    }
}