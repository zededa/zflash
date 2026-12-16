/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2022 Raspberry Pi Ltd
 */

import QtQuick
import QtQuick.Controls

import RpiImager

Button {
    id: control
    font.family: Style.fontFamily
    font.pointSize: Style.fontSizeSm
    font.weight: Style.fontWeightSemiBold
    font.capitalization: Font.MixedCase

    // Keep the painted button as tall as its hit area, including with Material Dense.
    topInset: 0
    bottomInset: 0
    leftPadding: Style.spacingLarge
    rightPadding: Style.spacingLarge
    verticalPadding: Style.spacingTiny
    implicitHeight: Math.max(Style.actionButtonHeight, implicitContentHeight + topPadding + bottomPadding)
    implicitWidth: Math.max(Style.buttonWidthMinimum, implicitContentWidth + leftPadding + rightPadding)

    // "danger" tints the label and border red (e.g. Cancel write)
    property bool danger: false
    
    // Allow instances to provide a custom accessibility description
    property string accessibleDescription: ""
    
    // Access imageWriter from parent context
    property var imageWriter: {
        var item = parent;
        while (item) {
            if (item.imageWriter !== undefined) {
                return item.imageWriter;
            }
            item = item.parent;
        }
        return null;
    }

    // The filled variant shares the same layout, focus handling and accessibility.
    property color labelColor: !enabled ? Style.disabledText : danger ? Style.err : Style.buttonForegroundColor
    property color fillColor: !enabled ? Style.surface
                            : danger && (hovered || down) ? Style.errBg
                            : hovered || down ? Style.buttonHoveredBackgroundColor : Style.buttonBackgroundColor
    property color outlineColor: danger && enabled ? Style.errBorder : Style.buttonBorderColor
    property color focusColor: Style.focusOutlineColor
    property real cornerRadius: Style.controlBorderRadius

    background: Rectangle {
        color: control.fillColor
        radius: (control.imageWriter && control.imageWriter.isEmbeddedMode()) ? Style.buttonBorderRadiusEmbedded : control.cornerRadius
        border.color: control.visualFocus ? control.focusColor : control.outlineColor
        border.width: control.visualFocus ? Style.focusOutlineWidth : 1
        opacity: control.enabled || control.highlighted ? 1.0 : 0.6
        antialiasing: true  // Smooth edges at non-integer scale factors
        clip: true  // Prevent content overflow at non-integer scale factors
    }

    contentItem: Text {
        text: control.text
        font: control.font
        color: control.labelColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight  // Truncate if layout constrains button below content width
    }

    activeFocusOnTab: true
    focusPolicy: Qt.TabFocus
    
    // Accessibility properties
    Accessible.role: Accessible.Button
    Accessible.name: {
        // Combine text with description in name since VoiceOver reads name more reliably
        var name = text
        var desc = accessibleDescription
        if (!enabled && desc !== "") {
            return name + ", " + desc + " (disabled)"
        } else if (!enabled) {
            return name + " (disabled)"
        } else if (desc !== "") {
            return name + ", " + desc
        } else {
            return name
        }
    }
    Accessible.description: ""
    Accessible.onPressAction: clicked()
    
    Keys.onEnterPressed: clicked()
    Keys.onReturnPressed: clicked()
}
