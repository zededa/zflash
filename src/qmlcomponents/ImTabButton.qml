/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2026 ZEDEDA, Inc.
 *
 * A tab in the ZEDEDA product style: plain text, with an accent underline on
 * the selected tab. Use inside a TabBar whose background is ImTabBarLine or
 * transparent.
 */

import QtQuick
import QtQuick.Controls

import RpiImager

TabButton {
    id: control
    property string iconName: ""
    readonly property color ink: checked ? Style.accentText : hovered ? Style.text : Style.muted

    font.family: Style.fontFamily
    font.pointSize: Style.fontSizeFormLabel
    font.weight: Style.fontWeightMedium
    width: implicitWidth
    implicitHeight: Style.scaled(40)
    leftPadding: 0
    rightPadding: 0

    contentItem: Row {
        spacing: Style.spacingTiny
        ImIcon {
            visible: control.iconName.length > 0
            anchors.verticalCenter: parent.verticalCenter
            name: control.iconName
            size: Style.scaled(18)
            color: control.ink
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: control.text
            font: control.font
            color: control.ink
        }
    }

    background: Item {
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 3
            color: control.checked ? Style.accent : "transparent"
        }
        Rectangle {
            // keyboard focus ring
            anchors.fill: parent
            anchors.bottomMargin: 4
            radius: Style.controlBorderRadius
            color: "transparent"
            border.color: control.visualFocus ? Style.focusOutlineColor : "transparent"
            border.width: control.visualFocus ? Style.focusOutlineWidth : 0
        }
    }

    Accessible.role: Accessible.PageTab
    Accessible.name: text
}
