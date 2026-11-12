/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2022 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls

import RpiImager

Button {
    id: control
    font.family: Style.fontFamily
    font.pointSize: Style.fontSizeSm
    font.weight: Style.fontWeightMedium
    // "danger" tints the label and border red (e.g. Cancel write)
    property bool danger: false
    
    // Allow instances to provide a custom accessibility description
    property string accessibleDescription: ""
    
    background: Rectangle {
        color: !control.enabled ? Style.surface
               : control.danger && (control.hovered || control.down) ? Style.errBg
               : (control.hovered || control.down) ? Style.buttonHoveredBackgroundColor : Style.buttonBackgroundColor
        radius: (control.imageWriter && control.imageWriter.isEmbeddedMode()) ? Style.buttonBorderRadiusEmbedded : Style.controlBorderRadius
        border.color: control.activeFocus ? Style.focusOutlineColor
                      : control.danger && control.enabled ? Style.errBorder : Style.popupBorderColor
        border.width: control.activeFocus ? Style.focusOutlineWidth : 1
        opacity: control.enabled ? 1.0 : 0.6
        antialiasing: true  // Smooth edges at non-integer scale factors
        clip: true  // Prevent content overflow at non-integer scale factors
    }

    // Size to fit content, with minimum width for short labels
    implicitWidth: Math.max(Style.buttonWidthMinimum, implicitContentWidth + leftPadding + rightPadding)
    
    contentItem: Text {
        text: control.text
        font: control.font
        color: !control.enabled ? Style.disabledText : control.danger ? Style.err : Style.buttonForegroundColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight  // Truncate if layout constrains button below content width
    }

    activeFocusOnTab: true
    focusPolicy: Qt.TabFocus
    
    // Accessibility properties
    Accessible.role: Accessible.Button
    Accessible.name: CommonStrings.controlAccessibleName(text, accessibleDescription, enabled)
    Accessible.description: ""
    Accessible.onPressAction: if (control.enabled) control.clicked()
    
    Keys.onEnterPressed: clicked()
    Keys.onReturnPressed: clicked()
}
