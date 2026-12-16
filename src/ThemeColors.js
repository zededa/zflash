// SPDX-License-Identifier: Apache-2.0
// Resolved sRGB values from zededa-services d79cd76c4, zedui-dev/src/design/tokens/generated/runtime.css.
// Each field is the camelCase form of the CSS variable. No network or browser dependency at runtime.
.pragma library

var palettes = {
    "light": {
        dark: false,
        background: "#f6f7f9", card: "#f9fafb", foreground: "#333e4d", muted: "#eaecf0", mutedForeground: "#4f5764", border: "#c9cfd9",
        primary: "#205fc5", primaryForeground: "#ffffff", btnPrimaryHover: "#5a78bf", input: "#c9cfd9", inputDisabledFg: "#818a98",
        sidebarBackground: "#f0f2f5", sidebarForeground: "#222c39", sidebarBorder: "#c9cfd9", sidebarPrimary: "#205fc5",
        progressBg: "#dce0e5", statusSuspect: "#6f5b20",
        badgeOnlineFg: "#1e6745", badgeOnlineBg: "#dbf0e6", badgeOnlineBorder: "#87c5a8",
        badgeErrorFg: "#a02222", badgeErrorBg: "#f6e4e4", badgeErrorBorder: "#ce8d8d",
        badgeInfoFg: "#1a4c9e", badgeInfoBg: "#e5ebf5", badgeInfoBorder: "#8da6ce",
        alertSuccessFg: "#19573a", alertSuccessBg: "#e2f3eb", alertSuccessBorder: "#87c5a8",
        alertErrorFg: "#931f1f", alertErrorBg: "#f7e8e8", alertErrorBorder: "#ce8d8d",
        alertInfoFg: "#17448c", alertInfoBg: "#e9eef7", alertInfoBorder: "#8da6ce"
    },
    // ZFlash dark uses the image picker’s graphite surfaces and soft blue accent.
    "dark": {
        dark: true,
        background: "#1d2024", card: "#272c32", foreground: "#f1f3f6", muted: "#2c3036", mutedForeground: "#a8b0bc", border: "#303337",
        primary: "#96d9ef", primaryForeground: "#122128", btnPrimaryHover: "#a6e3f7", input: "#3b4046", inputDisabledFg: "#a8b0bc",
        sidebarBackground: "#25292e", sidebarForeground: "#ced4dc", sidebarBorder: "#2d3238", sidebarPrimary: "#90d9ec",
        progressBg: "#363d45", statusSuspect: "#be9c37",
        badgeOnlineFg: "#92d4bf", badgeOnlineBg: "#112720", badgeOnlineBorder: "#255645",
        badgeErrorFg: "#d59090", badgeErrorBg: "#401c1c", badgeErrorBorder: "#883a3a",
        badgeInfoFg: "#6b99c7", badgeInfoBg: "#152637", badgeInfoBorder: "#2a4d6f",
        alertSuccessFg: "#a6d9c8", alertSuccessBg: "#112720", alertSuccessBorder: "#255645",
        alertErrorFg: "#e3b5b5", alertErrorBg: "#401c1c", alertErrorBorder: "#883a3a",
        alertInfoFg: "#b5cce3", alertInfoBg: "#111f2c", alertInfoBorder: "#23405c"
    },
    "solarized": {
        dark: false,
        background: "#fdf6e2", card: "#e8e0c9", foreground: "#344d55", muted: "#e1d9c1", mutedForeground: "#485d61", border: "#d7ccad",
        primary: "#1579c1", primaryForeground: "#fdf6e2", btnPrimaryHover: "#1274ba", input: "#d2c8ac", inputDisabledFg: "#485d61",
        sidebarBackground: "#e1d9c1", sidebarForeground: "#1d2930", sidebarBorder: "#e2dcca", sidebarPrimary: "#1579c1",
        progressBg: "#c9c0a6", statusSuspect: "#6f5b20",
        badgeOnlineFg: "#546100", badgeOnlineBg: "#ecf0d1", badgeOnlineBorder: "#b7c270",
        badgeErrorFg: "#941b19", badgeErrorBg: "#f6e0df", badgeErrorBorder: "#ca7472",
        badgeInfoFg: "#185581", badgeInfoBg: "#dae7f1", badgeInfoBorder: "#70a0c2",
        alertSuccessFg: "#505c00", alertSuccessBg: "#ecf0d1", alertSuccessBorder: "#b7c270",
        alertErrorFg: "#8c1a18", alertErrorBg: "#f6e0df", alertErrorBorder: "#c46564",
        alertInfoFg: "#165079", alertInfoBg: "#dae7f1", alertInfoBorder: "#699bbf"
    },
    "funky": {
        dark: true,
        background: "#1c1917", card: "#272320", foreground: "#ebe7e0", muted: "#2d2725", mutedForeground: "#8c8473", border: "#3e3632",
        primary: "#e0bd6c", primaryForeground: "#1c1917", btnPrimaryHover: "#e8c87d", input: "#322c29", inputDisabledFg: "#8c8473",
        sidebarBackground: "#221e1c", sidebarForeground: "#c6c1b9", sidebarBorder: "#38312e", sidebarPrimary: "#c8a6d9",
        progressBg: "#38312e", statusSuspect: "#be9c37",
        badgeOnlineFg: "#4db391", badgeOnlineBg: "#112720", badgeOnlineBorder: "#255645",
        badgeErrorFg: "#e98463", badgeErrorBg: "#43180a", badgeErrorBorder: "#9c3816",
        badgeInfoFg: "#6b99c7", badgeInfoBg: "#152637", badgeInfoBorder: "#2a4d6f",
        alertSuccessFg: "#a6d9c8", alertSuccessBg: "#112720", alertSuccessBorder: "#255645",
        alertErrorFg: "#e3b5b5", alertErrorBg: "#401c1c", alertErrorBorder: "#883a3a",
        alertInfoFg: "#b5cce3", alertInfoBg: "#111f2c", alertInfoBorder: "#23405c"
    },
    "ocean": {
        dark: true,
        background: "#152132", card: "#1b293c", foreground: "#dee8ed", muted: "#243042", mutedForeground: "#85a0ad", border: "#2b3a50",
        primary: "#25c2d0", primaryForeground: "#080e17", btnPrimaryHover: "#3ccfdd", input: "#2b3a50", inputDisabledFg: "#566881",
        sidebarBackground: "#121c2b", sidebarForeground: "#c8d4da", sidebarBorder: "#273549", sidebarPrimary: "#25c2d0",
        progressBg: "#243042", statusSuspect: "#be9c37",
        badgeOnlineFg: "#54d4a9", badgeOnlineBg: "#163b2f", badgeOnlineBorder: "#285d4b",
        badgeErrorFg: "#db7070", badgeErrorBg: "#431919", badgeErrorBorder: "#642b2b",
        badgeInfoFg: "#71b4d6", badgeInfoBg: "#1e333e", badgeInfoBorder: "#2e5060",
        alertSuccessFg: "#69d3b0", alertSuccessBg: "#18392e", alertSuccessBorder: "#285344",
        alertErrorFg: "#d77575", alertErrorBg: "#401c1c", alertErrorBorder: "#5a2b2b",
        alertInfoFg: "#79b5d2", alertInfoBg: "#1e333e", alertInfoBorder: "#2e4956"
    },
    "deep-ocean": {
        dark: true,
        background: "#0d1a26", card: "#122130", foreground: "#e0e8eb", muted: "#1c2936", mutedForeground: "#849ca4", border: "#243342",
        primary: "#00bbc2", primaryForeground: "#080f17", btnPrimaryHover: "#00d9e0", input: "#243342", inputDisabledFg: "#546678",
        sidebarBackground: "#0a141f", sidebarForeground: "#c9d5d9", sidebarBorder: "#202e3c", sidebarPrimary: "#00bbc2",
        progressBg: "#202e3c", statusSuspect: "#be9c37",
        badgeOnlineFg: "#42d7a5", badgeOnlineBg: "#143429", badgeOnlineBorder: "#255645",
        badgeErrorFg: "#dd5f5f", badgeErrorBg: "#3b1616", badgeErrorBorder: "#5d2828",
        badgeInfoFg: "#69b9d3", badgeInfoBg: "#1b3037", badgeInfoBorder: "#2b4e5a",
        alertSuccessFg: "#61d1ac", alertSuccessBg: "#153228", alertSuccessBorder: "#244c3f",
        alertErrorFg: "#d36969", alertErrorBg: "#391818", alertErrorBorder: "#532828",
        alertInfoFg: "#6eb6cf", alertInfoBg: "#1b3037", alertInfoBorder: "#2b4650"
    }
}
