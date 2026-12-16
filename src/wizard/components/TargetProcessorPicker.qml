// SPDX-License-Identifier: Apache-2.0

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import "../../qmlcomponents"
import RpiImager

GridLayout {
    id: picker

    required property var architectures
    required property string selection
    required property var imageWriter
    property bool inlineHeading: false
    signal selected(string architecture)

    visible: architectures.length > 1
    columns: inlineHeading ? 2 : 1
    rowSpacing: Style.spacingSmall
    columnSpacing: Style.spacingSmallPlus
    Accessible.role: Accessible.Grouping
    Accessible.name: heading.text

    // Tab visits the group once. Arrow keys move between processor choices.
    function focusItems() {
        return [help, choices.itemAt(architectures.indexOf(selection))]
    }

    GridLayout {
        columns: picker.inlineHeading ? 1 : 2
        Layout.fillWidth: true
        rowSpacing: 0
        Text {
            id: heading
            Layout.fillWidth: true
            text: qsTr("Target processor")
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(14)
            font.weight: Style.fontWeightSemiBold
            color: Style.text
            Accessible.role: Accessible.Heading
        }
        T.AbstractButton {
            id: help
            text: qsTr("Not sure?")
            implicitWidth: implicitContentWidth
            implicitHeight: Style.scaled(22)
            hoverEnabled: true
            activeFocusOnTab: true
            Accessible.name: qsTr("Help choosing the target processor")
            onClicked: processorHelp.open()
            Keys.onReturnPressed: clicked()
            Keys.onEnterPressed: clicked()
            contentItem: Text {
                text: help.text
                font.family: Style.fontFamily
                font.pixelSize: Style.scaled(12)
                font.weight: Style.fontWeightMedium
                font.underline: help.hovered || help.visualFocus
                verticalAlignment: Text.AlignVCenter
                color: help.hovered || help.visualFocus ? Style.text : Style.muted
            }
        }
    }

    Rectangle {
        id: track
        Layout.fillWidth: !picker.inlineHeading
        Layout.preferredWidth: picker.inlineHeading ? picker.width * 0.56 : 1
        readonly property int inset: Style.scaled(3)
        implicitHeight: segments.implicitHeight + 2 * inset
        radius: Style.controlBorderRadius
        color: Style.dark ? Style.tint(Style.surface, "black", 0.22) : Style.tint(Style.surface2, Style.border, 0.25)
        border.color: Style.tint(color, "black", 0.08)

        GridLayout {
            id: segments
            anchors.fill: parent
            anchors.margins: track.inset
            columns: Math.max(1, Math.floor(width / Style.scaled(105)))
            columnSpacing: track.inset
            rowSpacing: track.inset

            Repeater {
                id: choices
                model: picker.architectures
                delegate: T.AbstractButton {
                    id: option
                    required property string modelData
                    required property int index
                    readonly property bool current: picker.selection === modelData
                    readonly property string examples: modelData === "amd64" ? qsTr("PCs, servers and industrial\u00a0gateways")
                                                     : modelData === "arm64" ? qsTr("NVIDIA\u00a0Jetson, OnLogic\u00a0FR201, ARM\u00a0boards") : ""
                    readonly property string aliases: modelData === "amd64" ? "amd64 · x86-64"
                                                    : modelData === "arm64" ? "arm64 · AArch64" : ""
                    text: modelData === "amd64" ? qsTr("Intel / AMD") : modelData === "arm64" ? qsTr("ARM") : modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: modelData === "amd64" ? 112 : 100
                    implicitHeight: Style.scaled(34)
                    hoverEnabled: true
                    activeFocusOnTab: current
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: text
                    Accessible.description: examples + " " + aliases
                    Accessible.checkable: true
                    Accessible.checked: current
                    Accessible.onPressAction: clicked()
                    onClicked: {
                        // Move focus before the previous choice drops out of the tab order.
                        if (!activeFocus)
                            forceActiveFocus(Qt.MouseFocusReason)
                        picker.selected(modelData)
                    }
                    Keys.onReturnPressed: clicked()
                    Keys.onEnterPressed: clicked()
                    Keys.onLeftPressed: move(-1)
                    Keys.onRightPressed: move(1)
                    Keys.onUpPressed: move(-1)
                    Keys.onDownPressed: move(1)

                    function move(offset) {
                        const next = (index + offset + choices.count) % choices.count
                        choices.itemAt(next).forceActiveFocus(Qt.TabFocusReason)
                        picker.selected(picker.architectures[next])
                    }

                    background: Rectangle {
                        radius: Style.scaled(7)
                        color: option.current ? (Style.dark ? Style.tint(Style.surface, Style.text, 0.18) : Style.surface)
                             : option.hovered ? Style.tint(track.color, Style.text, 0.07) : "transparent"
                        border.width: option.visualFocus ? Style.focusOutlineWidth : option.current ? 1 : 0
                        border.color: option.visualFocus ? Style.focusOutlineColor : Style.tint(color, Style.text, 0.06)
                    }
                    contentItem: Item {
                        Row {
                            anchors.centerIn: parent
                            spacing: Style.scaled(6)
                            ImIcon {
                                visible: option.current
                                anchors.verticalCenter: parent.verticalCenter
                                name: "check"
                                size: Style.scaled(14)
                                strokeWidth: 2.4
                            }
                            Text {
                                text: option.text
                                font.family: Style.fontFamily
                                font.pixelSize: Style.scaled(14)
                                font.weight: option.current ? Style.fontWeightSemiBold : Style.fontWeightMedium
                                color: option.current || option.hovered ? Style.text : Style.muted
                            }
                        }
                    }
                }
            }
        }
    }

    BaseDialog {
        id: processorHelp
        imageWriter: picker.imageWriter
        parent: Overlay.overlay
        title: qsTr("Which processor should I choose?")
        header: null
        focus: true
        implicitWidth: Style.scaled(460)
        Component.onCompleted: registerFocusGroup("help", function() {
            return [instructions, intelHelp, armHelp, closeHelp]
        })

        Text {
            Layout.fillWidth: true
            text: processorHelp.title
            wrapMode: Text.WordWrap
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(20)
            font.weight: Style.fontWeightSemiBold
            color: Style.text
            Accessible.role: Accessible.Heading
        }
        WizardDescriptionText {
            id: instructions
            Layout.preferredWidth: 1
            font.pointSize: Style.fontSizeSm
            text: qsTr("Check the processor specifications of the device that will run EVE-OS. It may use a different processor from this computer.")
        }
        WizardDescriptionText {
            id: intelHelp
            Layout.preferredWidth: 1
            font.pointSize: Style.fontSizeSm
            color: Style.text
            text: qsTr("Choose Intel / AMD for x86-64, x64 or amd64. Examples include Intel Core, Intel Xeon and AMD Ryzen.")
        }
        WizardDescriptionText {
            id: armHelp
            Layout.preferredWidth: 1
            font.pointSize: Style.fontSizeSm
            color: Style.text
            text: qsTr("Choose ARM for arm64 or AArch64. Examples include NVIDIA Jetson and OnLogic FR201.")
        }
        ImButtonRed {
            id: closeHelp
            Layout.alignment: Qt.AlignRight
            text: qsTr("Got it")
            onClicked: processorHelp.close()
        }
    }
}
