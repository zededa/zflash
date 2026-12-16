/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2026 ZEDEDA, Inc.
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../qmlcomponents"
import RpiImager

Rectangle {
    id: rail

    required property var wizard
    signal settingsRequested()

    // The old width is useful when reopening the sidebar, but does not opt
    // existing users into labels. A missing boolean setting defaults to false.
    property bool expanded: wizard.imageWriter.getBoolSetting("sidebarExpanded")
    property int expandedWidth: {
        const saved = parseInt(wizard.imageWriter.getStringSetting("sidebarWidth"), 10)
        return isNaN(saved) ? Style.sidebarWidth : clampWidth(saved)
    }
    function clampWidth(value) {
        return Math.max(Style.sidebarMinWidth, Math.min(Style.sidebarMaxWidth, Math.round(value)))
    }

    readonly property int compactWidth: Style.scaled(84)
    readonly property int inset: Math.round((compactWidth - Style.sidebarItemHeight) / 2)
    readonly property int availableWidth: Math.max(Style.sidebarMinWidth, wizard.width - Style.scaled(558))
    property real reveal: expanded ? 1 : 0
    Behavior on reveal {
        enabled: !PlatformHelper.prefersReducedMotion()
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }

    Layout.preferredWidth: compactWidth + (Math.min(expandedWidth, availableWidth) - compactWidth) * reveal
    Layout.minimumWidth: compactWidth
    Layout.maximumWidth: Style.sidebarMaxWidth
    Layout.fillHeight: true
    color: Style.sidebarBackgroundColour
    clip: true

    readonly property var navigationButtons: {
        const buttons = []
        for (let i = 0; i < steps.count; ++i)
            buttons.push(steps.itemAt(i))
        return buttons.concat([expandButton, optionsButton])
    }

    Item {
        id: heading
        anchors.top: parent.top
        anchors.topMargin: Math.max(Style.spacingExtraLarge, rail.SafeArea.margins.top + Style.scaled(18))
        width: parent.width
        height: Style.scaled(38)
        Accessible.role: Accessible.Heading
        Accessible.name: "ZFlash"

        Image {
            id: bolt
            x: Math.round((rail.compactWidth - width) / 2)
            width: parent.height
            height: width
            source: Style.selectedIcon.source
            sourceSize: Qt.size(width * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            Accessible.ignored: true
        }
        Image {
            anchors.left: bolt.right
            anchors.leftMargin: Style.spacingSmall
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(Style.scaled(98), Math.max(0, rail.width - x - Style.spacingSmall))
            height: Style.scaled(24)
            source: Style.productWordmark
            sourceSize: Qt.size(Style.scaled(98) * Screen.devicePixelRatio, height * Screen.devicePixelRatio)
            fillMode: Image.PreserveAspectFit
            opacity: rail.reveal
            visible: opacity > 0
            Accessible.ignored: true
        }
        HoverHandler { id: logoHover }
        ToolTip.visible: !rail.expanded && logoHover.hovered
        ToolTip.text: "ZFlash"
        ToolTip.delay: 300
    }

    component RailButton: AbstractButton {
        id: control

        required property string iconName
        property int step: -1
        property string detail: ""
        readonly property bool current: step >= 0 && step === rail.wizard.currentStep
        readonly property bool completed: step >= 0 && step < rail.wizard.currentStep
        readonly property color ink: current ? Style.sidebarTextOnActiveColor
                                   : step < 0 || !enabled ? Style.muted : Style.sidebarTextOnInactiveColor
        readonly property string hint: step < 0 ? text : qsTr("%1 · %2 of %3")
            .arg(text).arg(step + 1).arg(rail.wizard.stepNames.length)

        x: rail.inset
        width: parent.width - 2 * rail.inset
        height: step < 0 ? Style.scaled(42) : Style.sidebarItemHeight
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Keys.onReturnPressed: click()
        Keys.onEnterPressed: click()
        Accessible.name: hint
        Accessible.description: completed ? (detail ? qsTr("Completed, %1").arg(detail) : qsTr("Completed"))
                                         : current ? qsTr("Current step") : ""
        Accessible.onPressAction: click()

        HoverHandler {
            id: pointer
            cursorShape: control.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        }

        background: Rectangle {
            color: control.hovered || control.down ? Style.tint(rail.color, Style.text, 0.08) : "transparent"
            radius: rail.wizard.imageWriter.isEmbeddedMode() ? Style.sidebarItemBorderRadiusEmbedded : Style.sidebarItemBorderRadius
            border.color: Style.focusOutlineColor
            border.width: control.visualFocus ? Style.focusOutlineWidth : 0

            // The icon rail uses connectors. Expanded steps show their position in text.
            Rectangle {
                visible: control.current
                opacity: 1 - rail.reveal
                x: -rail.inset
                anchors.verticalCenter: parent.verticalCenter
                width: Style.scaled(3)
                height: Style.scaled(27)
                radius: width / 2
                color: Style.sidebarTextOnActiveColor
            }
            Rectangle {
                visible: control.step > 0
                opacity: 1 - rail.reveal
                x: Math.floor((Style.sidebarItemHeight - width) / 2)
                y: -stepColumn.spacing - Style.scaled(4)
                width: Math.max(1, Style.scaled(1))
                height: stepColumn.spacing + Style.scaled(8)
                color: control.completed || control.current ? Style.tint(rail.color, Style.accent, 0.75)
                                                          : Style.tint(rail.color, Style.sidebarTextOnInactiveColor, 0.22)
            }
        }

        contentItem: Item {
            Item {
                width: Style.sidebarItemHeight
                height: parent.height
                ImIcon {
                    anchors.centerIn: parent
                    name: control.iconName
                    size: Style.scaled(control.step < 0 ? 22 : 23)
                    strokeWidth: 1.8
                    color: control.ink
                }
                Rectangle {
                    visible: control.completed
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Style.scaled(3)
                    width: Style.scaled(18)
                    height: width
                    radius: width / 2
                    color: rail.expanded ? "transparent" : Style.accent
                    border.color: control.hovered ? Style.tint(rail.color, Style.text, 0.08) : rail.color
                    border.width: rail.expanded ? 0 : Style.scaled(2)
                    ImIcon {
                        anchors.centerIn: parent
                        name: "check"
                        size: Style.scaled(rail.expanded ? 13 : 10)
                        strokeWidth: rail.expanded ? 2.6 : 3.5
                        color: rail.expanded ? Style.sidebarTextOnInactiveColor : Style.accentContrast
                    }
                }
            }

            Column {
                x: Style.sidebarItemHeight + Style.spacingXSmall
                width: Math.max(0, parent.width - x - Style.spacingTiny)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.spacingXXSmall
                opacity: rail.reveal
                visible: width > 0 && opacity > 0

                Text {
                    id: label
                    width: parent.width
                    text: control.text
                    textFormat: Text.PlainText
                    color: control.ink
                    font.family: Style.fontFamily
                    font.weight: control.step < 0 ? Style.fontWeightMedium : Style.fontWeightSemiBold
                    font.pixelSize: Style.scaled(control.step < 0 ? 13 : 14)
                    elide: Text.ElideRight
                    Accessible.ignored: true
                }
                Text {
                    id: summary
                    width: parent.width
                    text: control.current ? qsTr("Step %1 of %2").arg(control.step + 1).arg(rail.wizard.stepNames.length)
                                          : control.completed ? control.detail : ""
                    visible: text.length > 0
                    textFormat: Text.PlainText
                    color: Style.muted
                    font.family: Style.fontFamily
                    font.pixelSize: Style.scaled(12)
                    fontSizeMode: control.current ? Text.HorizontalFit : Text.FixedSize
                    minimumPixelSize: Style.scaled(10)
                    elide: Text.ElideRight
                    Accessible.ignored: true
                }
            }
        }

        ToolTip {
            id: hintPopup
            x: control.width + Style.spacingSmall
            y: (control.height - height) / 2
            delay: control.visualFocus ? 0 : 300
            // A fading popup can intercept the first click on the row underneath.
            exit: null
            visible: (pointer.hovered || control.visualFocus) &&
                     (!rail.expanded || label.truncated || (summary.visible && summary.truncated))
            text: control.hint + (control.detail && (control.completed || control.current) ? "\n" + control.detail : "")
            contentItem: Text {
                text: hintPopup.text
                textFormat: Text.PlainText
                font.family: Style.fontFamily
                font.pixelSize: Style.scaled(13)
                lineHeight: 1.25
                color: Style.text
                elide: Text.ElideRight
            }
            padding: Style.spacingSmall
            width: Math.min(implicitWidth, Style.scaled(320))
            background: Rectangle {
                color: Style.surface
                border.color: Style.buttonBorderColor
                radius: Style.controlBorderRadius
            }
        }
    }

    Flickable {
        id: scroll
        anchors.top: heading.bottom
        anchors.topMargin: Style.scaled(44)
        anchors.bottom: actions.top
        width: parent.width
        contentWidth: width
        contentHeight: stepColumn.height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Column {
            id: stepColumn
            width: scroll.width
            spacing: Style.scaled(17)
            Repeater {
                id: steps
                model: rail.wizard.stepNames.length
                delegate: RailButton {
                    required property int index
                    step: index
                    text: rail.wizard.stepNames[index]
                    detail: rail.wizard.stepDetails[index] || ""
                    iconName: ["disc", "drive", "sliders", "review"][index]
                    enabled: !rail.wizard.isWriting && (completed || rail.wizard.isStepPermissible(index))
                    onClicked: rail.wizard.navigate(index)
                    onActiveFocusChanged: {
                        if (activeFocus && scroll.contentHeight > scroll.height)
                            scroll.contentY = Math.max(y + height - scroll.height, Math.min(y, scroll.contentY))
                    }
                }
            }
        }
    }

    Column {
        id: actions
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Style.scaled(17)
        width: parent.width
        spacing: Style.spacingXXSmall
        RailButton {
            id: expandButton
            iconName: rail.expanded ? "sidebar-close" : "sidebar-open"
            text: rail.expanded ? qsTr("Collapse sidebar") : qsTr("Expand sidebar")
            onClicked: {
                rail.expanded = !rail.expanded
                rail.wizard.imageWriter.setSetting("sidebarExpanded", rail.expanded)
            }
        }
        RailButton {
            id: optionsButton
            iconName: "settings"
            text: qsTr("Settings")
            onClicked: rail.settingsRequested()
        }
    }

    // Resize only the open sidebar, preserving the chosen width across toggles.
    MouseArea {
        anchors.right: parent.right
        height: parent.height
        width: Style.sidebarDragHandleWidth
        enabled: rail.expanded
        hoverEnabled: true
        cursorShape: Qt.SplitHCursor
        property real startX
        property int startWidth
        onPressed: mouse => {
            startX = mouse.x + x
            startWidth = rail.width
        }
        onPositionChanged: mouse => {
            if (pressed)
                rail.expandedWidth = rail.clampWidth(startWidth + mouse.x + x - startX)
        }
        onReleased: rail.wizard.imageWriter.setSetting("sidebarWidth", rail.expandedWidth.toString())
        onDoubleClicked: {
            rail.expandedWidth = Style.sidebarWidth
            rail.wizard.imageWriter.setSetting("sidebarWidth", rail.expandedWidth.toString())
        }
        Accessible.role: Accessible.Separator
        Accessible.name: qsTr("Sidebar resize handle")
        Rectangle {
            anchors.right: parent.right
            height: parent.height
            width: 1
            color: parent.containsMouse || parent.pressed ? Style.accent : Style.sidebarBorderColour
        }
    }
}
