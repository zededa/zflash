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
    Loader {
        id: celebration
        anchors.fill: parent
        anchors.margins: -root.pageMargin
        anchors.bottomMargin: 0
        active: false
        enabled: false
        clip: true
        opacity: Math.max(0, 1 - resultScroll.contentY / Style.scaled(40))
        Accessible.ignored: true
        sourceComponent: CompletionConfetti {
            originY: root.pageMargin + resultColumn.y + successMark.y + successMark.height / 2
            onFinished: celebration.active = false
        }
    },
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
                id: successMark
                name: "check-circle"
                size: Style.scaled(68)
                strokeWidth: 1.5
                color: Style.ok
                Layout.alignment: Qt.AlignHCenter
            }

            Text {
                id: choicesHeading
                text: wizardContainer.saveToFile
                      ? (imageWriter.writeVerified ? qsTr("Image saved and verified") : qsTr("Image saved"))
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
                visible: !wizardContainer.saveToFile
                text: {
                    if (imageWriter.driveEjected)
                        return imageWriter.writeVerified ? qsTr("Write verified. You can safely remove the drive.")
                                                         : qsTr("Drive ejected. You can remove it safely.")
                    if (Qt.platform.os === "osx")
                        return imageWriter.writeVerified ? qsTr("Write verified. Eject the drive in Finder before removing it.")
                                                         : qsTr("Eject the drive in Finder before removing it.")
                    return imageWriter.writeVerified ? qsTr("Write verified. Eject the drive before removing it.")
                                                     : qsTr("Eject the drive before removing it.")
                }
                font.pointSize: Style.fontSizeSm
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
                visible: !imageWriter.writeVerified
                kind: "warn"
                text: qsTr("Verification skipped. The written image has not been checked.")
                Accessible.role: Accessible.StatusBar
                Accessible.name: text
            }

            Rectangle {
                Layout.topMargin: Style.spacingMedium
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.inputBorder
            }

            GridLayout {
                Layout.fillWidth: true
                Layout.topMargin: Style.spacingSmall
                Layout.bottomMargin: Style.spacingSmall
                columns: 2
                columnSpacing: Style.formColumnSpacing
                rowSpacing: Style.spacingSmallPlus

                SummaryLabel {
                    id: osLabel
                    text: qsTr("Image")
                    Layout.preferredWidth: Style.scaled(124)
                    Accessible.name: text + ": " + osValue.text
                }
                SummaryValue {
                    id: osValue
                    text: wizardContainer.selectedOsName || CommonStrings.noImageSelected
                }

                SummaryLabel {
                    id: storageLabel
                    text: wizardContainer.saveToFile ? qsTr("File") : qsTr("Drive")
                    Accessible.name: text + ": " + storageValue.text
                }
                SummaryValue {
                    id: storageValue
                    text: wizardContainer.saveFileInfo?.name
                          ?? [wizardContainer.selectedStorageName, wizardContainer.selectedStorageDetail].filter(Boolean).join(" · ")
                }

                SummaryLabel {
                    id: folderLabel
                    visible: wizardContainer.saveToFile
                    text: qsTr("Folder")
                    Accessible.name: text + ": " + folderValue.text
                }
                SummaryValue {
                    id: folderValue
                    visible: wizardContainer.saveToFile
                    text: wizardContainer.saveFileInfo?.folder ?? ""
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

            Rectangle {
                Layout.fillWidth: true
                Layout.bottomMargin: Style.spacingSmall
                implicitHeight: 1
                color: Style.inputBorder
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
                        : qsTr("To flash this image later, choose “Local file” in ZFlash.")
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
            Layout.minimumWidth: Style.wizardButtonWidthMinimum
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
            Layout.minimumWidth: Style.wizardButtonWidthMinimum
            onClicked: {
                // Return to storage selection to write the same image to another SD card
                // This preserves device, OS, and customization settings
                wizardContainer.resetToWriteStep()
            }
        }
    ]
    
    Component.onCompleted: {
        // Only a new, successful result gets a burst. Leaving Done destroys it.
        celebration.active = imageWriter.writeState === ImageWriter.Succeeded
                             && !PlatformHelper.prefersReducedMotion()

        // Register the result and the summary as focus groups
        registerFocusGroup("choices", function() {
            return [choicesHeading, ejectInstruction, osLabel, storageLabel, folderLabel, configLabel].filter(item => item.visible)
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
