import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Item {
    id: root
    required property var studio
    required property var theme
    property bool active: false
    readonly property string moduleId: "Master DSP · Processamento"

    visible: root.active
    implicitHeight: section.implicitHeight

                    InspectorSection {
            id: section
                        width: root.width
                        theme: root.theme
                        visible: root.active
                        title: "MASTER DSP · PROCESSAMENTO"
                        moduleId: "Master DSP · Processamento"
                        activeModule: root.active ? "Master DSP · Processamento" : ""
                        
                        summary: "EQ · filtros · dinâmica · delay · estéreo · limiter"
    
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            RowLayout {
                                Layout.fillWidth: true
                                Item { Layout.fillWidth: true }
                                Button {
                                    text: "↺ Resetar processamento"
                                    Layout.preferredHeight: 28
                                    font.pixelSize: 10
                                    onClicked: root.studio.resetAudioFx()
                                    ToolTip.visible: hovered
                                    ToolTip.text: "Restaurar todos os parâmetros DSP master aos valores padrão"
                                }
                            }
                            Label {
                                text: "CADEIA MASTER · PROCESSAMENTO REAL EM TEMPO DE ÁUDIO"
                                color: root.theme.sectionHeader
                                font.pixelSize: 11
                                font.bold: true
                            }
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 2
                                rowSpacing: 2
                                columnSpacing: 12
                                Repeater {
                                    model: [
                                        {key:"eq", label:"EQ 3 bandas"},
                                        {key:"filters", label:"Filtros HP / LP"},
                                        {key:"gate", label:"Noise Gate"},
                                        {key:"compressor", label:"Compressor"},
                                        {key:"drive", label:"Drive / Saturação"},
                                        {key:"delay", label:"Delay estéreo"},
                                        {key:"stereo", label:"Largura estéreo"},
                                        {key:"limiter", label:"Limiter de saída"}
                                    ]
                                    delegate: Switch {
                                        palette.highlight: root.theme.accent
                                        required property var modelData
                                        text: modelData.label
                                        checked: Boolean(root.studio.audioFxParameters[modelData.key])
                                        onToggled: root.studio.setAudioFxEnabled(modelData.key, checked)
                                        Layout.fillWidth: true
                                    }
                                }
                            }
                            Label { text: "GANHO E FILTROS"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                            GridLayout {
                                Layout.fillWidth: true; columns: 2; columnSpacing: 14; rowSpacing: 4
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "inputGainDb"; caption: "Input gain (dB)"; from: -24; to: 24; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "outputGainDb"; caption: "Output gain (dB)"; from: -24; to: 12; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "highPassHz"; caption: "High-pass (Hz)"; from: 20; to: 1000; stepSize: 5; decimals: 0 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "lowPassHz"; caption: "Low-pass (Hz)"; from: 1000; to: 20000; stepSize: 100; decimals: 0 }
                            }
                            Label { text: "EQUALIZADOR · 3 BANDAS"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                            GridLayout {
                                Layout.fillWidth: true; columns: 3; columnSpacing: 10
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "lowEqDb"; caption: "Low (dB)"; from: -12; to: 12; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "midEqDb"; caption: "Mid (dB)"; from: -12; to: 12; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "highEqDb"; caption: "High (dB)"; from: -12; to: 12; stepSize: 0.5 }
                            }
                            Label { text: "DINÂMICA E SATURAÇÃO"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                            GridLayout {
                                Layout.fillWidth: true; columns: 2; columnSpacing: 14
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "gateThresholdDb"; caption: "Gate threshold (dB)"; from: -80; to: -12; stepSize: 1 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "compressorThresholdDb"; caption: "Comp. threshold (dB)"; from: -48; to: 0; stepSize: 1 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "compressorRatio"; caption: "Compressor ratio"; from: 1; to: 20; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "compressorAttackMs"; caption: "Attack (ms)"; from: 0.1; to: 100; stepSize: 0.5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "compressorReleaseMs"; caption: "Release (ms)"; from: 10; to: 1000; stepSize: 5 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "driveDb"; caption: "Drive (dB)"; from: 0; to: 24; stepSize: 0.5 }
                            }
                            Label { text: "TEMPO, ESTÉREO E SAÍDA"; color: root.theme.sectionHeader; font.pixelSize: 11; font.bold: true }
                            GridLayout {
                                Layout.fillWidth: true; columns: 2; columnSpacing: 14
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "delayTimeMs"; caption: "Delay time (ms)"; from: 1; to: 1900; stepSize: 1; decimals: 0 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "delayFeedback"; caption: "Feedback"; from: 0; to: 0.92; stepSize: 0.01; decimals: 2 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "delayMix"; caption: "Delay mix"; from: 0; to: 1; stepSize: 0.01; decimals: 2 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "stereoWidth"; caption: "Stereo width"; from: 0; to: 2; stepSize: 0.01; decimals: 2 }
                                AudioFxControl { studio: root.studio; theme: root.theme; parameter: "limiterCeilingDb"; caption: "Limiter ceiling (dB)"; from: -12; to: 0; stepSize: 0.1 }
                            }
                            Label {
                                text: "L  P " + root.studio.audioFxPeakLeftDb.toFixed(1) + " / R " + root.studio.audioFxPeakRightDb.toFixed(1) +
                                      " dBFS   ·   RMS L/R " + root.studio.audioFxRmsLeftDb.toFixed(1) + " / " +
                                      root.studio.audioFxRmsRightDb.toFixed(1) + " dBFS"
                                color: root.theme.textMain; font.pixelSize: 11; font.family: root.theme.technicalFont
                            }
                            Label {
                                text: "Reverb e Chorus permanecem no FluidSynth. Esta cadeia atua no master estéreo; processamento independente por faixa exige barramentos separados."
                                color: root.theme.textMuted; font.pixelSize: 11; wrapMode: Text.WordWrap; Layout.fillWidth: true
                            }
                        }
                    }
}
