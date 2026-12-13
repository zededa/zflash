// SPDX-License-Identifier: Apache-2.0

import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import RpiImager

FocusScope {
    id: picker
    signal selected(string key)

    implicitHeight: layout.implicitHeight
    implicitWidth: layout.implicitWidth
    activeFocusOnTab: true
    Accessible.role: Accessible.Grouping
    Accessible.name: qsTr("App icon")

    function move(offset) {
        const options = Style.iconOptions
        const index = options.indexOf(Style.selectedIcon)
        selected(options[(index + offset + options.length) % options.length].key)
    }
    Keys.onLeftPressed: move(-1)
    Keys.onRightPressed: move(1)

    ColumnLayout {
        id: layout
        width: parent.width
        spacing: Style.spacingTiny

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: qsTr("App icon")
                color: Style.text
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeFormLabel
                font.weight: Style.fontWeightMedium
            }
            Text {
                text: Style.selectedIcon.name
                color: Style.muted
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Style.scaled(4)

            Repeater {
                model: Style.iconOptions
                delegate: T.AbstractButton {
                    id: tile
                    required property var modelData
                    readonly property bool current: Style.selectedIcon.key === modelData.key
                    readonly property bool automatic: modelData.key === "default"
                    Layout.fillWidth: true
                    implicitWidth: Style.scaled(40)
                    implicitHeight: Style.scaled(40)
                    focus: current
                    activeFocusOnTab: false
                    hoverEnabled: true
                    text: modelData.name
                    onClicked: picker.selected(modelData.key)
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: text
                    Accessible.checkable: true
                    Accessible.checked: current
                    Accessible.onPressAction: clicked()

                    background: Rectangle {
                        anchors.centerIn: parent
                        width: tile.height
                        height: width
                        radius: Style.controlBorderRadius
                        color: tile.hovered || tile.automatic ? Style.surface2 : "transparent"
                        border.width: tile.current ? 2 : 0
                        border.color: Style.accent
                    }
                    contentItem: Item {
                        ImIcon {
                            visible: tile.automatic
                            anchors.centerIn: parent
                            name: "monitor"
                            size: Style.scaled(20)
                            color: tile.current ? Style.accentText : Style.muted
                        }
                        Image {
                            visible: !tile.automatic
                            anchors.centerIn: parent
                            width: Style.scaled(30)
                            height: width
                            source: tile.automatic ? "" : tile.modelData.source
                            sourceSize: Qt.size(Math.round(width * Screen.devicePixelRatio),
                                                Math.round(height * Screen.devicePixelRatio))
                            Accessible.ignored: true
                            Rectangle {
                                anchors.fill: parent
                                radius: parent.width * 0.22
                                color: "transparent"
                                border.color: Style.tint(Style.surface, Style.text, 0.22)
                            }
                        }
                    }
                }
            }
        }
    }
}
