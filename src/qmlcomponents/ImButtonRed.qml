/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2022 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import RpiImager

// Primary action. Stopping a write uses a red outline, confirming erasure a red fill.
ImButton {
    highlighted: true
    property bool destructive: false

    labelColor: !enabled ? Style.disabledText
              : destructive ? "white" : danger ? Style.err : Style.button2ForegroundColor
    fillColor: !enabled ? Style.surface2
             : destructive ? (hovered || down ? "#aa2222" : "#c63131")
             : danger ? (hovered || down ? Style.errBg : Style.surface)
             : hovered || down ? Style.button2HoveredBackgroundColor : Style.button2BackgroundColor
    outlineColor: danger && enabled ? Style.errBorder : "transparent"
    focusColor: danger ? Style.err : Style.accentStrong
}
