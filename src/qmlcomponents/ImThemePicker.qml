// SPDX-License-Identifier: Apache-2.0

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import RpiImager

AbstractButton {
    id: picker

    signal selected(string mode)
    readonly property int selectedIndex: Style.themeIndex(Style.themeMode)
    text: Style.themeOptions[selectedIndex].name
    implicitWidth: Math.max(Style.scaled(168), contentItem.implicitWidth + leftPadding + rightPadding)
    implicitHeight: Style.buttonHeightStandard
    leftPadding: Style.spacingSmallPlus
    rightPadding: Style.spacingSmallPlus
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.name: qsTr("Appearance: %1").arg(text)
    onClicked: menu.open()
    Keys.onDownPressed: menu.open()
    Keys.onReturnPressed: menu.open()
    Keys.onEnterPressed: menu.open()

    background: Rectangle {
        color: picker.hovered || menu.visible ? Style.surface2 : Style.surface
        border.width: picker.visualFocus ? Style.focusOutlineWidth : 1
        border.color: picker.visualFocus ? Style.focusOutlineColor : Style.border
        radius: Style.controlBorderRadius
    }

    contentItem: RowLayout {
        spacing: Style.spacingTiny
        ImIcon {
            name: Style.themeMode === "system" ? "monitor" : Style.dark ? "moon" : "sun"
            size: Style.scaled(17)
            color: Style.muted
        }
        Text {
            Layout.fillWidth: true
            text: picker.text
            color: Style.text
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeSm
            font.weight: Style.fontWeightMedium
        }
        ImIcon {
            name: "chevron-down"
            size: Style.scaled(16)
            rotation: menu.visible ? 180 : 0
            color: Style.muted
        }
    }

    Menu {
        id: menu
        popupType: Popup.Item
        x: picker.width - width
        y: picker.height + Style.spacingXSmall
        width: Math.max(picker.width, Style.scaled(192))
        padding: Style.spacingXSmall
        margins: Style.spacingTiny
        onOpened: currentIndex = picker.selectedIndex

        background: Rectangle {
            color: Style.surface
            border.color: Style.border
            radius: Style.controlBorderRadius
        }

        Repeater {
            model: Style.themeOptions
            delegate: MenuItem {
                id: option
                required property var modelData
                readonly property var swatch: Style.colorsFor(modelData.key)
                readonly property bool current: Style.themeMode === modelData.key
                implicitHeight: Style.buttonHeightStandard
                text: modelData.name
                onTriggered: picker.selected(modelData.key)
                Accessible.checkable: true
                Accessible.checked: current
                background: Rectangle {
                    color: option.highlighted ? Style.accentSoft : "transparent"
                    radius: Style.controlBorderRadius - 3
                    border.width: option.visualFocus ? Style.focusOutlineWidth : 0
                    border.color: Style.focusOutlineColor
                }
                contentItem: RowLayout {
                    spacing: Style.spacingSmall
                    Rectangle {
                        visible: option.modelData.key !== "system"
                        implicitWidth: Style.scaled(24)
                        implicitHeight: Style.scaled(18)
                        radius: Style.scaled(4)
                        color: option.swatch.background
                        border.color: Style.formControlBorderColor
                        Rectangle {
                            anchors.centerIn: parent
                            width: Style.scaled(12)
                            height: Style.scaled(6)
                            radius: height / 2
                            color: option.swatch.primary
                        }
                    }
                    ImIcon {
                        visible: option.modelData.key === "system"
                        name: "monitor"
                        size: Style.scaled(18)
                        Layout.leftMargin: Style.scaled(3)
                        Layout.rightMargin: Style.scaled(3)
                        color: Style.muted
                    }
                    Text {
                        Layout.fillWidth: true
                        text: option.text
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeSm
                        font.weight: option.current ? Style.fontWeightMedium : Font.Normal
                        color: Style.text
                    }
                    ImIcon {
                        visible: option.current
                        name: "check"
                        color: Style.accentText
                        size: Style.scaled(18)
                    }
                }
            }
        }
    }
}
