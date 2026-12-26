import QtQuick

QtObject {
    // --- Superfícies ---
    readonly property color background:       "#101112"
    readonly property color surface:          "#1B1D20"
    readonly property color surfaceRaised:    "#24272A"
    readonly property color surfaceDeep:      "#111315"   // faders, text fields
    readonly property color surfaceSelected:  "#302C25"   // item selecionado / cena ativa
    readonly property color masterBg:         "#1B1D20"   // coluna MASTER
    readonly property color canvasBg:         "#151719"   // frame de conteúdo central
    readonly property color canvasBorder:     "#373A3D"

    // --- Linhas e bordas ---
    readonly property color line:             "#373A3D"
    readonly property color lineStrong:       "#414448"
    readonly property color lineSoft:         "#555753"

    // --- Texto ---
    readonly property color textMain:         "#F1F0EA"
    readonly property color textSoft:         "#B7B4AA"
    readonly property color textMuted:        "#A7A69F"
    readonly property color textStrong:       "#FFFFFF"

    // --- Acentos ---
    readonly property color accent:           "#C6A15B"
    readonly property color accentSoft:       "#51442D"
    readonly property color accentBorder:     "#C6A15B"
    readonly property color sectionHeader:    "#D8C69F"
    readonly property color warning:          "#D6A34A"

    // --- Estados ---
    readonly property color success:          "#79A88B"
    readonly property color successBorder:    "#557A65"
    readonly property color danger:           "#B9786B"
    readonly property color dangerBg:         "#48263D"
    readonly property color dangerBorder:     "#8B3D54"
    readonly property color dangerText:       "#F2C4CE"
    readonly property color soloBg:           "#594523"

    // --- Botões genéricos ---
    readonly property color buttonBg:         "#51442D"
    readonly property color buttonBorder:     "#C6A15B"

    // --- Master (texto sobre fundo escuro dourado) ---
    readonly property color masterText:       "#F2E4C5"

    // --- Knob ---
    readonly property color knobOuterBg:      "#151719"
    readonly property color knobOuterBorder:  "#777873"
    readonly property color knobInnerBg:      "#2B2D2F"
    readonly property color knobInnerBorder:  "#555753"
    readonly property color knobPointer:      "#D6A34A"
    readonly property color knobCaption:      "#B7B4AA"

    // --- Fader ---
    readonly property color faderTrackBg:     "#111315"
    readonly property color faderTrackBorder: "#414448"
    readonly property color faderHandleBg:    "#2B2E30"
    readonly property color faderHandleBorder:"#A7A69F"
    readonly property color faderHandleCenter:"#E7E4D9"
    readonly property color faderHandleLine:  "#6E706D"

    // --- Tipografia ---
    readonly property string interfaceFont:   "Inter"
    readonly property string technicalFont:   "JetBrains Mono"
}
