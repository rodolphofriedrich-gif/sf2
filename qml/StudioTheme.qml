import QtQuick

QtObject {
    // Grafite frio
    readonly property color background:       "#0F0F14"
    readonly property color surface:          "#17171F"
    readonly property color surfaceRaised:    "#1E1E29"
    readonly property color surfaceDeep:      "#121218"
    readonly property color surfaceSelected:  "#252535"
    readonly property color masterBg:         "#17171F"
    readonly property color canvasBg:         "#13131A"
    readonly property color canvasBorder:     "#2C2C3D"

    // Bordas
    readonly property color line:             "#2C2C3D"
    readonly property color lineStrong:       "#3D3D56"
    readonly property color lineSoft:         "#4B4B61"

    // Texto
    readonly property color textMain:         "#F1F0F7"
    readonly property color textSoft:         "#B4B2C8"
    readonly property color textMuted:        "#9997B2"
    readonly property color textStrong:       "#F1F0F7"

    // Roxo / violeta
    readonly property color accent:           "#9D6BFF"
    readonly property color accentStrong:     "#7C3AED"
    readonly property color accentSoft:       "#302344"
    readonly property color accentBorder:     "#8B5CF6"
    readonly property color accentLight:      "#C4B5FD"
    readonly property color sectionHeader:    "#C4B5FD"
    readonly property color warning:          "#FBBF24"
    readonly property color scrollbarThumb:   "#B79AFF"
    readonly property color scrollbarHover:   "#D5C4FF"
    readonly property color scrollbarPressed: "#9D6BFF"

    // Estados semânticos
    readonly property color success:          "#34D399"
    readonly property color successBorder:    "#267D62"
    readonly property color danger:           "#EF4444"
    readonly property color dangerBg:         "#3A1825"
    readonly property color dangerBorder:     "#8E294B"
    readonly property color dangerText:       "#FECdd3"
    readonly property color soloBg:           "#4A3511"

    // Botões
    readonly property color buttonBg:         "#5426A8"
    readonly property color buttonBorder:     "#9D6BFF"

    // Master
    readonly property color masterText:       "#F1F0F7"

    // Knob
    readonly property color knobOuterBg:      "#151520"
    readonly property color knobOuterBorder:  "#3D3D56"
    readonly property color knobInnerBg:      "#1E1E29"
    readonly property color knobInnerBorder:  "#3D3D56"
    readonly property color knobPointer:      "#C4B5FD"
    readonly property color knobCaption:      "#B4B2C8"

    // Fader
    readonly property color faderTrackBg:     "#121218"
    readonly property color faderTrackBorder: "#3D3D56"
    readonly property color faderHandleBg:    "#2A2A3A"
    readonly property color faderHandleBorder:"#8B5CF6"
    readonly property color faderHandleCenter:"#C4B5FD"
    readonly property color faderHandleLine:  "#7C3AED"

    readonly property string interfaceFont:   "Inter"
    readonly property string technicalFont:   "JetBrains Mono"
}
