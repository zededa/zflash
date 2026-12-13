// SPDX-License-Identifier: Apache-2.0

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Templates as T
import "../../qmlcomponents"
import RpiImager

ColumnLayout {
    id: picker

    required property var architectures
    required property string selection
    required property var imageWriter
    property bool compact: false
    signal selected(string architecture)

    visible: architectures.length > 1
    spacing: Style.spacingXSmall
    Accessible.role: Accessible.Grouping
    Accessible.name: heading.text

    // Tab visits the group once. Arrow keys move between processor choices.
    function focusItems() {
        return [help, choices.itemAt(architectures.indexOf(selection))]
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            id: heading
            Layout.fillWidth: true
            text: qsTr("Target processor")
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(17)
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
                font.pixelSize: Style.scaled(13)
                font.weight: Style.fontWeightMedium
                font.underline: help.hovered || help.visualFocus
                verticalAlignment: Text.AlignVCenter
                color: Style.accentText
            }
        }
    }

    WizardDescriptionText {
        text: qsTr("Choose the processor in the device that will run EVE-OS.")
        font.pointSize: 13 * Style.fontScale
    }

    GridLayout {
        id: cards
        Layout.fillWidth: true
        Layout.topMargin: picker.compact ? Style.spacingXXSmall : Style.spacingTiny
        columns: width < Style.scaled(450) ? 1 : 2
        columnSpacing: Style.scaled(16)
        rowSpacing: Style.spacingTiny

        Repeater {
            id: choices
            model: picker.architectures
            delegate: T.AbstractButton {
                id: card
                required property string modelData
                required property int index
                readonly property bool current: picker.selection === modelData
                readonly property string examples: modelData === "amd64" ? qsTr("PCs, servers and industrial gateways")
                                                 : modelData === "arm64" ? qsTr("NVIDIA Jetson, OnLogic FR201 and ARM boards") : ""
                readonly property string aliases: modelData === "amd64" ? "amd64 · x86-64"
                                                : modelData === "arm64" ? "arm64 · AArch64" : ""
                text: modelData === "amd64" ? qsTr("Intel / AMD") : modelData === "arm64" ? qsTr("ARM") : modelData
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredWidth: 1
                horizontalPadding: picker.compact ? Style.spacingSmallPlus : Style.scaled(18)
                verticalPadding: picker.compact ? Style.spacingSmall : Style.scaled(16)
                implicitHeight: Math.max(Style.scaled(picker.compact ? 88 : 103),
                                         implicitContentHeight + topPadding + bottomPadding)
                hoverEnabled: true
                activeFocusOnTab: current
                Accessible.role: Accessible.RadioButton
                Accessible.name: text
                Accessible.description: examples + " " + aliases
                Accessible.checkable: true
                Accessible.checked: current
                Accessible.onPressAction: clicked()
                onClicked: picker.selected(modelData)
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()
                Keys.onLeftPressed: move(-1)
                Keys.onRightPressed: move(1)
                Keys.onUpPressed: move(-1)
                Keys.onDownPressed: move(1)

                function move(offset) {
                    const next = choices.itemAt((index + offset + choices.count) % choices.count)
                    next.forceActiveFocus(Qt.TabFocusReason)
                    picker.selected(next.modelData)
                }

                background: Rectangle {
                    radius: 12
                    color: card.current ? Style.accentSoft : card.hovered ? Style.surface2 : Style.surface
                    border.color: card.current || card.visualFocus ? Style.accent : Style.inputBorder
                    border.width: card.visualFocus ? 3 : card.current ? 1.5 : 1
                }
                contentItem: ColumnLayout {
                    spacing: Style.scaled(picker.compact ? 4 : 7)
                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            Layout.fillWidth: true
                            text: card.text
                            font.family: Style.fontFamily
                            font.pixelSize: Style.scaled(18)
                            font.weight: Style.fontWeightSemiBold
                            color: Style.text
                            wrapMode: Text.Wrap
                        }
                        Rectangle {
                            visible: card.current
                            implicitWidth: Style.scaled(19)
                            implicitHeight: implicitWidth
                            radius: width / 2
                            color: Style.accent
                            ImIcon {
                                anchors.centerIn: parent
                                name: "check"
                                size: Style.scaled(14)
                                color: Style.accentContrast
                            }
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.examples
                        visible: text.length > 0
                        font.family: Style.fontFamily
                        font.pixelSize: Style.scaled(13)
                        color: Style.tint(Style.muted, Style.text, 0.36)
                        wrapMode: Text.WordWrap
                    }
                    Text {
                        Layout.fillWidth: true
                        text: card.aliases
                        visible: text.length > 0
                        font.family: Style.fontFamilyMono
                        font.pixelSize: Style.scaled(12)
                        color: card.current ? Style.accentText : Style.muted
                    }
                }
            }
        }
    }

    BaseDialog {
        id: processorHelp
        imageWriter: picker.imageWriter
        parent: Overlay.overlay
        anchors.centerIn: parent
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
