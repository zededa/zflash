/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2020 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import QtQuick.Controls
import QtQuick.Layouts
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root
    
    required property ImageWriter imageWriter
    required property var wizardContainer
    
    title: ""
    showBackButton: false
    showNextButton: false

    component SummaryLabel: Text {
        font.pointSize: Style.fontSizeFormLabel
        font.family: Style.fontFamily
        color: Style.muted
        Layout.alignment: Qt.AlignTop
        Accessible.role: Accessible.StaticText
        Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
        focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
        activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
    }

    component SummaryValue: Text {
        font.pointSize: Style.fontSizeFormLabel
        font.family: Style.fontFamily
        color: Style.text
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        textFormat: Text.PlainText
        Accessible.ignored: true   // Read as part of the label
    }

    // Content
    content: [
    Flickable {
        id: resultScroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, resultColumn.implicitHeight)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ImScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: resultColumn
            width: Math.min(Style.scaled(560), resultScroll.width - Style.scrollBarWidth * 2)
            x: (resultScroll.width - width) / 2
            y: Math.max(0, (resultScroll.height - implicitHeight) / 2)
            spacing: Style.spacingSmallPlus

            ImIcon {
                name: "check-circle"
                size: Style.scaled(68)
                strokeWidth: 1.5
                color: Style.ok
                Layout.alignment: Qt.AlignHCenter
            }

            Text {
                id: choicesHeading
                text: wizardContainer.saveToFile ? qsTr("Image saved")
                      : imageWriter.writeVerified ? qsTr("Installer ready") : qsTr("Write complete")
                font.pixelSize: Style.scaled(30)
                font.letterSpacing: -0.8
                font.family: Style.fontFamily
                font.weight: Style.fontWeightSemiBold
                color: Style.text
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                Accessible.role: Accessible.Heading
                Accessible.name: text
                Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
                activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
            }

            Text {
                id: ejectInstruction
                text: wizardContainer.saveToFile ? qsTr("Saved as %1").arg(wizardContainer.saveFilePath)
                      : imageWriter.driveEjected ? qsTr("Drive ejected. You can remove it safely.")
                      : Qt.platform.os === "osx" ? qsTr("Eject the drive in Finder before removing it.")
                      : qsTr("Eject the drive before removing it from your computer.")
                font.pointSize: Style.fontSizeDescription
                font.family: Style.fontFamily
                color: Style.text
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                Accessible.role: Accessible.StaticText
                Accessible.name: text
                Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
                activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
            }

            ImBanner {
                Layout.fillWidth: true
                kind: imageWriter.writeVerified ? "ok" : "warn"
                text: imageWriter.writeVerified ? qsTr("Write verified") : qsTr("Verification skipped. The written image has not been checked.")
                Accessible.role: Accessible.StatusBar
                Accessible.name: text
            }

            ImCard {
                Layout.fillWidth: true
                padding: 0

                GridLayout {
                    id: choicesGrid
                    Layout.fillWidth: true
                    Layout.margins: Style.cardPadding
                    Layout.topMargin: Style.spacingSmallPlus
                    Layout.bottomMargin: Style.spacingSmallPlus
                    columns: 2
                    columnSpacing: Style.formColumnSpacing
                    rowSpacing: Style.spacingTiny

                    SummaryLabel {
                        id: osLabel
                        text: qsTr("Image")
                        Layout.preferredWidth: Style.scaled(110)
                        Accessible.name: text + ": " + osValue.text
                    }
                    SummaryValue {
                        id: osValue
                        text: wizardContainer.selectedOsName || CommonStrings.noImageSelected
                    }

                    SummaryLabel {
                        id: storageLabel
                        text: wizardContainer.saveToFile ? qsTr("Saved to") : qsTr("Storage")
                        Accessible.name: text + ": " + storageValue.text
                    }
                    SummaryValue {
                        id: storageValue
                        text: wizardContainer.saveToFile ? wizardContainer.saveFilePath
                                                         : [wizardContainer.selectedStorageName, wizardContainer.selectedStorageDetail].filter(Boolean).join(" · ")
                    }

                    SummaryLabel {
                        id: configLabel
                        text: qsTr("Configuration")
                        Accessible.name: text + ": " + configValue.text
                    }
                    SummaryValue {
                        id: configValue
                        text: wizardContainer.eveConfigSummary()
                    }
                }
            }

            // Next step for the person holding the drive
            Text {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: !wizardContainer.saveToFile
                      ? qsTr("Boot the target device from this drive to install EVE-OS.")
                      : wizardContainer.saveVariant === "nettar"
                        ? qsTr("Use the file for network (PXE) installation. It already contains your configuration.")
                      : wizardContainer.eveIsIsoImage
                        ? qsTr("Use the file for network (PXE) installation, or write it to a drive later: choose \"Local file\" on the first page.")
                        : qsTr("To write it to a drive later, choose \"Local file\" on the first page. It already contains your configuration.")
                font.pointSize: Style.fontSizeDescription
                font.family: Style.fontFamily
                color: Style.muted
                wrapMode: Text.WordWrap
            }
        }
    }
    ]
    
    // Custom button container - network info is automatically added by WizardStepBase
    customButtonContainer: [
        ImButton {
            id: finishButton
            text: imageWriter.isEmbeddedMode() ? qsTr("Reboot") : CommonStrings.finish
            accessibleDescription: imageWriter.isEmbeddedMode() ? qsTr("Reboot the system to apply changes") : qsTr("Close ZFlash and exit the application")
            enabled: true
            activeFocusOnTab: true
            Layout.minimumWidth: Style.buttonWidthMinimum
            Layout.preferredHeight: Style.scaled(44)
            leftPadding: Style.spacingLarge
            rightPadding: Style.spacingLarge
            topInset: 0
            bottomInset: 0
            font.capitalization: Font.MixedCase
            font.weight: Style.fontWeightSemiBold
            onClicked: {
                if (ImageWriterSingleton.isEmbeddedMode()) {
                    ImageWriterSingleton.reboot()
                } else {
                    // Close the application
                    // Advanced options settings are already saved
                    Qt.quit()
                }
            }
        },

        Item { Layout.fillWidth: true },

        ImButtonRed {
            id: writeAnotherButton
            text: qsTr("Flash another drive")
            accessibleDescription: qsTr("Return to storage selection to write the same image to another storage device")
            enabled: true
            activeFocusOnTab: true
            Layout.minimumWidth: Style.buttonWidthMinimum
            Layout.preferredHeight: Style.scaled(44)
            leftPadding: Style.spacingLarge
            rightPadding: Style.spacingLarge
            topInset: 0
            bottomInset: 0
            font.capitalization: Font.MixedCase
            font.weight: Style.fontWeightSemiBold
            onClicked: {
                // Return to storage selection to write the same image to another SD card
                // This preserves device, OS, and customization settings
                wizardContainer.resetToWriteStep()
            }
        }
    ]
    
    Component.onCompleted: {
        // Register the result and the summary as focus groups
        registerFocusGroup("choices", function() {
            return [choicesHeading, ejectInstruction, osLabel, storageLabel, configLabel]
        }, 0)

        // Register custom buttons as the last focus group
        registerFocusGroup("buttons", function() {
            return [finishButton, writeAnotherButton]
        }, 3)
        
        // Ensure focus order is built after custom buttons are fully instantiated
        Qt.callLater(function() {
            rebuildFocusOrder()
        })
    }

} 
