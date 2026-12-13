/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2026 ZEDEDA, Inc.
 *
 * A collapsed section shows its summary. An open section aligns the fields
 * with the title and the vertical guide with the disclosure arrow.
 */

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T

import RpiImager

Rectangle {
    id: root

    property string title: ""
    /** One line shown at the right of the header while closed. */
    property string summary: ""
    /** Short text for a pill in the header, e.g. "2 set"; "" for none. */
    property string badge: ""
    property bool expanded: false
    default property alias content: body.data
    property alias header: header

    color: expanded ? Style.surface : "transparent"
    border.color: Style.border
    border.width: expanded ? 1 : 0
    radius: expanded ? Style.sectionBorderRadius : Style.sidebarItemBorderRadius
    implicitHeight: header.height + (expanded ? body.implicitHeight + Style.spacingSmallPlus + Style.cardPadding : 0)
    implicitWidth: Style.scaled(300)
    opacity: enabled ? 1.0 : 0.55

    Rectangle {
        visible: !root.expanded
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Style.border
    }

    T.AbstractButton {
        id: header
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: Style.scaled(50)
        activeFocusOnTab: true
        focusPolicy: Qt.TabFocus
        hoverEnabled: true
        onClicked: root.expanded = !root.expanded
        Keys.onReturnPressed: clicked()
        Keys.onEnterPressed: clicked()
        Keys.onSpacePressed: clicked()

        background: Rectangle {
            radius: root.radius
            bottomLeftRadius: root.expanded ? 0 : radius
            bottomRightRadius: bottomLeftRadius
            color: root.expanded ? Style.tint(Style.surface, Style.accent, header.hovered ? 0.13 : 0.09)
                                 : header.hovered ? Style.surface2 : "transparent"
            border.width: header.visualFocus ? Style.focusOutlineWidth : root.expanded ? 1 : 0
            border.color: header.visualFocus ? Style.focusOutlineColor : Style.border
        }

        leftPadding: Style.scaled(14)
        rightPadding: Style.scaled(16)

        contentItem: RowLayout {
            id: heading
            spacing: Style.spacingSmall

            // A font glyph respects the scroll viewport even with Qt software rendering.
            Text {
                id: chevron
                Layout.preferredWidth: Style.scaled(18)
                horizontalAlignment: Text.AlignHCenter
                font.family: Style.fontFamily
                font.pixelSize: Style.scaled(21)
                color: root.expanded ? Style.accentText : Style.muted
                text: "›"
                rotation: root.expanded ? 90 : 0
                Accessible.ignored: true
                Behavior on rotation { NumberAnimation { duration: 120 } }
            }
            Text {
                text: root.title
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeFormLabel
                font.weight: Style.fontWeightSemiBold
                color: root.expanded ? Style.accentText : Style.text
            }
            Text {
                Layout.fillWidth: true
                text: root.expanded ? "" : root.summary
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
                color: Style.muted
                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
            }
            ImPill {
                visible: root.badge.length > 0
                text: root.badge
                kind: "neutral"
            }
        }

        Accessible.role: Accessible.Button
        Accessible.name: root.title + (root.summary.length > 0 ? ", " + root.summary : "")
                         + (root.expanded ? qsTr(", open") : qsTr(", closed"))
        Accessible.onPressAction: clicked()
    }

    Rectangle {
        visible: root.expanded
        anchors.top: body.top
        anchors.bottom: body.bottom
        x: Math.round(header.leftPadding + (chevron.width - width) / 2)
        width: Style.scaled(2)
        radius: width / 2
        color: Style.tint(Style.surface, Style.accent, 0.30)
    }

    ColumnLayout {
        id: body
        visible: root.expanded
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.leftMargin: header.leftPadding + chevron.width + heading.spacing
        anchors.rightMargin: Style.cardPadding
        anchors.topMargin: Style.spacingSmallPlus
        spacing: Style.spacingSmallPlus
    }
}
