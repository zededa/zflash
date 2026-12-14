/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 ZEDEDA, Inc.
 */

pragma Singleton

import QtQuick
import RpiImager
import "ThemeColors.js" as Themes

Item {
    id: root

    // === TEXT SCALING ===
    // Platform text-scaling factor (1.0 = default, 1.5 = 150%, etc.)
    // Reflects OS-level accessibility preferences (Windows "Make text bigger",
    // GNOME text-scaling-factor, etc.) that Qt QML does not honour automatically.
    // DPI normalization is handled by Qt via font.pointSize + screen logical DPI.
    readonly property real textScale: PlatformHelper.textScaleFactor

    // Font-specific scale: DPI correction (72/96 on Windows/Linux, 1.0 on macOS)
    // multiplied by the accessibility text scale. Applied only to font sizes so
    // that layout, spacing, and button sizes are unaffected.
    readonly property real fontScale: PlatformHelper.fontDpiCorrection * textScale

    // Scale a base value by the text scaling factor, rounding to nearest int.
    function scaled(base) { return Math.round(base * textScale) }

    // === THEME ===
    // Keep the stored preference separate from the resolved system appearance.
    property string themeMode: "system"
    readonly property var themeOptions: [
        { key: "light", name: qsTr("Light") },
        { key: "dark", name: qsTr("Dark") },
        { key: "solarized", name: qsTr("Solarized") },
        { key: "funky", name: qsTr("Funky") },
        { key: "ocean", name: qsTr("Ocean") },
        { key: "deep-ocean", name: qsTr("Deep Ocean") },
        { key: "system", name: qsTr("System") }
    ]
    function themeIndex(mode) {
        return themeOptions.findIndex(option => option.key === mode)
    }
    readonly property string systemTheme: Qt.styleHints.colorScheme === Qt.ColorScheme.Dark ? "dark" : "light"
    function colorsFor(mode) {
        return Themes.palettes[mode === "system" ? systemTheme : mode]
    }
    readonly property var colors: colorsFor(themeMode)
    readonly property bool dark: colors.dark
    readonly property url productWordmark: Qt.resolvedUrl(dark ? "icons/zflash-on-dark.svg" : "icons/zflash-on-light.svg")

    // Only stable keys are stored in settings. Resolve artwork from the bundled options.
    property string iconMode: "default"
    readonly property var iconOptions: [
        { key: "default", name: qsTr("Default"), source: Qt.resolvedUrl("icons/zflash-mark.svg") },
        { key: "classic", name: qsTr("Classic"), source: Qt.resolvedUrl("icons/app-icon.svg") },
        { key: "classic-dark", name: qsTr("Classic Dark"), source: Qt.resolvedUrl("icons/app-icon-dark.svg") }
    ].concat(themeOptions.filter(option => option.key !== "system").map(option => ({
        key: option.key, name: option.name,
        source: Qt.resolvedUrl("icons/app-icon-theme-" + option.key + ".svg")
    })))
    function iconFor(key) {
        return iconOptions.find(option => option.key === key) || iconOptions[0]
    }
    readonly property var selectedIcon: iconFor(iconMode)
    readonly property url desktopIcon: selectedIcon.key !== "default" ? selectedIcon.source
                                     : Qt.platform.os === "osx" ? ""
                                     : iconFor(dark ? "classic-dark" : "classic").source

    function tint(base: color, ink: color, amount: real): color {
        return Qt.tint(base, Qt.rgba(ink.r, ink.g, ink.b, amount))
    }

    readonly property color bg: colors.background
    readonly property color surface: colors.card
    readonly property color surface2: colors.muted
    readonly property color border: colors.border
    readonly property color inputBorder: colors.input
    readonly property color text: colors.foreground
    // Keep text readable on tinted cards, selected rows and primary buttons.
    readonly property color muted: themeMode === "funky"
                                   ? tint(colors.mutedForeground, text, 0.1) : colors.mutedForeground
    readonly property color disabledText: colors.inputDisabledFg
    readonly property color accent: colors.primary
    readonly property color accentStrong: dark ? colors.btnPrimaryHover : Qt.darker(accent, 1.12)
    readonly property color accentSoft: tint(surface, accent, 0.10)
    readonly property color accentText: themeMode === "solarized" ? Qt.darker(accent, 1.35) : accent
    readonly property color accentContrast: themeMode === "solarized" ? "#ffffff" : colors.primaryForeground
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.60)

    // Status pills, banners and progress
    readonly property color ok: colors.badgeOnlineFg
    readonly property color okBg: colors.badgeOnlineBg
    readonly property color okBorder: colors.badgeOnlineBorder
    readonly property color warn: colors.statusSuspect
    readonly property color warnBg: Qt.rgba(warn.r, warn.g, warn.b, 0.10)
    readonly property color warnBorder: Qt.rgba(warn.r, warn.g, warn.b, 0.40)
    readonly property color err: themeMode === "deep-ocean" ? colors.alertErrorFg : colors.badgeErrorFg
    readonly property color errBg: colors.badgeErrorBg
    readonly property color errBorder: colors.badgeErrorBorder
    readonly property color info: colors.badgeInfoFg
    readonly property color infoBg: colors.badgeInfoBg
    readonly property color infoBorder: colors.badgeInfoBorder
    readonly property color neutral: accentText
    readonly property color neutralBg: accentSoft
    readonly property color neutralBorder: tint(surface, accent, 0.35)
    readonly property color track: colors.progressBg

    // === COLORS — role tokens used throughout the QML ===
    readonly property color mainBackgroundColor: bg

    // Older names kept so existing references keep working; they resolve to
    // the palette above.
    readonly property color zededaNavy: text
    readonly property color zededaNavyDark: text
    readonly property color zededaOrange: accent
    readonly property color zededaLightBlue: accentSoft
    readonly property color zededaCharcoal: text
    readonly property color raspberryRed: accent
    readonly property color transparent: "transparent"

    // Secondary button
    readonly property color buttonBackgroundColor: surface
    readonly property color buttonBorderColor: dark ? tint(surface, text, 0.18) : inputBorder
    readonly property color buttonForegroundColor: text
    readonly property color buttonFocusedBackgroundColor: surface2
    readonly property color buttonHoveredBackgroundColor: surface2

    // Primary button (filled accent)
    readonly property color button2BackgroundColor: accent
    readonly property color button2ForegroundColor: accentContrast
    readonly property color button2FocusedBackgroundColor: accentStrong
    readonly property color button2HoveredBackgroundColor: accentStrong
    readonly property color button2HoveredForegroundColor: accentContrast

    readonly property color ctaBackgroundColor: accent
    readonly property color ctaForegroundColor: accentContrast
    readonly property color ctaHoveredBackgroundColor: accentStrong

    readonly property color titleBackgroundColor: surface2
    readonly property color titleSeparatorColor: border
    readonly property color popupBorderColor: border

    readonly property color listViewRowBackgroundColor: surface
    readonly property color listViewHoverRowBackgroundColor: surface2
    readonly property color listViewHighlightColor: accentSoft

    // Utility translucent colors
    readonly property color translucentWhite10: Qt.rgba(1, 1, 1, 0.1)
    readonly property color translucentWhite30: Qt.rgba(1, 1, 1, 0.3)

    readonly property color textDescriptionColor: muted

    // Sidebar
    readonly property color sidebarActiveBackgroundColor: tint(sidebarBackgroundColour, colors.sidebarPrimary, 0.10)
    readonly property color sidebarTextOnActiveColor: themeMode === "solarized" ? accentText : colors.sidebarPrimary
    readonly property color sidebarTextOnInactiveColor: colors.sidebarForeground
    readonly property color sidebarTextDisabledColor: muted
    readonly property color sidebarControlBorderColor: border
    readonly property color sidebarBackgroundColour: colors.sidebarBackground
    readonly property color sidebarBorderColour: colors.sidebarBorder

    // Metadata / captions in list views
    readonly property color textMetadataColor: muted
    readonly property color subtitleColor: muted

    // Progress bar
    readonly property color progressBarTextColor: text
    readonly property color progressBarVerifyForegroundColor: ok
    readonly property color progressBarBackgroundColor: track
    readonly property color progressBarWritingForegroundColor: accent
    readonly property color progressBarTrackColor: track

    readonly property color lanbarBackgroundColor: warnBg

    // Form controls
    readonly property color formLabelColor: text
    readonly property color formLabelErrorColor: err
    readonly property color formLabelDisabledColor: disabledText
    readonly property color formControlActiveColor: accent
    readonly property color formControlBorderColor: tint(surface, text, 0.52)   // unchecked boxes / radios

    readonly property color embeddedModeInfoTextColor: accentContrast

    // Status indicators
    readonly property color statusSuccess: ok
    readonly property color statusError:   err
    readonly property color statusWarning: warn
    readonly property color statusInfo:    info

    // Focus / outline
    readonly property color focusOutlineColor: accent
    readonly property int focusOutlineWidth: 2
    readonly property int focusOutlineRadius: 10
    readonly property int focusOutlineMargin: -4

    // === FONTS ===
    // Inter, in four static weights that all register under the family
    // "Inter"; pick the weight with font.weight (or font.bold for 700).
    readonly property string fontFamily: inter.status === FontLoader.Ready ? inter.name : "sans-serif"
    readonly property string fontFamilyLight: fontFamily
    readonly property string fontFamilyBold: fontFamily
    readonly property string fontFamilyMono: Qt.platform.os === "osx" ? "Menlo"
                                             : Qt.platform.os === "windows" ? "Consolas" : "monospace"
    readonly property int fontWeightMedium: Font.Medium       // 500: buttons, labels, active items
    readonly property int fontWeightSemiBold: Font.DemiBold   // 600: headings

    // Font sizes (point sizes — DPI-aware, scaled by Qt based on screen logical DPI)
    // Additionally scaled by the OS accessibility text-scaling factor.
    // Base scale (single source of truth)
    readonly property real fontSizeXs: Math.round(12 * fontScale)
    readonly property real fontSizeSm: Math.round(14 * fontScale)
    readonly property real fontSizeMd: Math.round(16 * fontScale)
    readonly property real fontSizeXl: Math.round(24 * fontScale)

    // Role tokens mapped to base scale
    readonly property real fontSizeTitle: fontSizeXl
    readonly property real fontSizeHeading: fontSizeMd
    readonly property real fontSizeLargeHeading: fontSizeMd
    readonly property real fontSizeFormLabel: fontSizeSm
    readonly property real fontSizeSubtitle: fontSizeSm
    readonly property real fontSizeDescription: fontSizeXs
    readonly property real fontSizeInput: fontSizeSm
    readonly property real fontSizeCaption: fontSizeXs
    readonly property real fontSizeSmall: fontSizeXs
    readonly property real fontSizeSidebarItem: fontSizeSm

    // === SPACING (scaled by text scale factor) ===
    readonly property int spacingXXSmall: scaled(2)
    readonly property int spacingXSmall: scaled(5)
    readonly property int spacingTiny: scaled(8)
    readonly property int spacingSmall: scaled(10)
    readonly property int spacingSmallPlus: scaled(12)
    readonly property int spacingMedium: scaled(15)
    readonly property int spacingLarge: scaled(20)
    readonly property int spacingExtraLarge: scaled(30)

    // === SIZES (scaled by text scale factor) ===
    readonly property int buttonHeightStandard: scaled(40)
    readonly property int actionButtonHeight: scaled(44)
    readonly property int buttonWidthMinimum: scaled(82)
    readonly property int wizardButtonWidthMinimum: scaled(120)
    readonly property int buttonWidthSkip: scaled(150)

    readonly property int sectionMaxWidth: scaled(500)
    readonly property int sectionMargins: scaled(24)
    readonly property int sectionPadding: scaled(16)
    readonly property int sectionBorderWidth: 1          // not scaled — visual decoration
    readonly property int sectionBorderRadius: 16        // cards — not scaled, visual decoration
    // Embedded (kiosk) mode squares off corners (radius 0) to avoid software-renderer
    // antialiasing artifacts. Fixed for the session, so evaluated once.
    readonly property bool embeddedMode: ImageWriterSingleton.isEmbeddedMode()
    // Corner radius to use, given `normalRadius` as the non-embedded value.
    function cornerRadius(normalRadius) { return embeddedMode ? 0 : normalRadius }
    readonly property int listItemBorderRadius: 10       // not scaled — visual decoration
    readonly property int controlBorderRadius: 10        // buttons, inputs, selects
    readonly property int pillBorderRadius: 999
    readonly property int listItemPadding: scaled(15)
    readonly property int cardPadding: scaled(20)
    readonly property int scrollBarWidth: scaled(10)
    readonly property int sidebarWidth: scaled(236)
    readonly property int sidebarMinWidth: scaled(150)
    readonly property int sidebarMaxWidth: scaled(350)
    readonly property int sidebarDragHandleWidth: scaled(8)
    readonly property color sidebarDragHandleHoverColor: listViewHoverRowBackgroundColor
    readonly property color sidebarDragHandleHoverBackground: Qt.rgba(
        listViewHoverRowBackgroundColor.r,
        listViewHoverRowBackgroundColor.g,
        listViewHoverRowBackgroundColor.b, 0.3)
    readonly property int sidebarItemBorderRadius: 12    // not scaled — visual decoration
    // Embedded-mode overrides (0 radius to avoid software renderer artifacts)
    readonly property int sectionBorderRadiusEmbedded: 0
    readonly property int listItemBorderRadiusEmbedded: 0
    readonly property int sidebarItemBorderRadiusEmbedded: 0
    readonly property int buttonBorderRadiusEmbedded: 0
    // Sidebar item heights
    readonly property int sidebarItemHeight: scaled(54)
    readonly property int sidebarSubItemHeight: sidebarItemHeight - scaled(12)

    // === LAYOUT (scaled by text scale factor) ===
    readonly property int formColumnSpacing: scaled(20)
    readonly property int formRowSpacing: scaled(15)
    readonly property int stepContentMargins: scaled(24)
    readonly property int stepContentSpacing: scaled(16)

    // Font loaders
    FontLoader { id: inter;         source: "fonts/Inter-Regular.ttf" }
    FontLoader { id: interMedium;   source: "fonts/Inter-Medium.ttf" }
    FontLoader { id: interSemiBold; source: "fonts/Inter-SemiBold.ttf" }
    FontLoader { id: interBold;     source: "fonts/Inter-Bold.ttf" }
}
