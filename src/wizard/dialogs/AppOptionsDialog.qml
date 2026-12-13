/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Window
import "../../qmlcomponents"

import RpiImager

BaseDialog {
    id: popup
    
    title: qsTr("Settings")
    header: null  // The heading in the content layout participates in keyboard navigation.
    property var wizardContainer: null
    property bool isInitializing: false
    // Preview the palette as it is picked. Only Save commits the change.
    property string savedTheme: "system"
    property string savedIcon: "default"

    // True while a write is in progress. Used to gate actions that don't make
    // sense mid-write (e.g. clearing saved customisation). Mirrors the
    // definition in WizardContainer/WritingStep.
    readonly property bool isWriting: {
        var s = ImageWriterSingleton.writeState
        return s === ImageWriterSingleton.Preparing || s === ImageWriterSingleton.Writing ||
               s === ImageWriterSingleton.Verifying || s === ImageWriterSingleton.Finalizing ||
               s === ImageWriterSingleton.Cancelling
    }

    // Custom escape handling
    function escapePressed() {
        popup.close()
    }

    // Keep the Tab focus chain in sync if a write starts/finishes while the
    // dialog is open — the Clear button enters/leaves the order with it.
    onIsWritingChanged: requestFocusRebuild()

    // Dynamic width that updates when language/text changes
    implicitWidth: Math.max(
        chkBeep.naturalWidth,
        chkEject.naturalWidth,
        chkDisableWarnings.naturalWidth
    ) + Style.cardPadding * 2

    // Register focus groups when component is ready
    Component.onCompleted: {
        // Register focus groups
        registerFocusGroup("header", function(){
            // Only include header text when screen reader is active (otherwise it's not focusable)
            if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                return [headerText]
            }
            return []
        }, 0)
        registerFocusGroup("options", function(){
            return [appearance, iconPicker, chkBeep.focusItem, chkEject.focusItem, chkDisableWarnings.focusItem]
        }, 1)
        registerFocusGroup("buttons", function(){
            return [cancelButton, saveButton]
        }, 2)
    }

    // Header
    FocusableHeading {
        id: headerText
        text: popup.title
        font.pointSize: Math.round(20 * Style.fontScale)
        font.family: Style.fontFamilyBold
        font.weight: Style.fontWeightSemiBold
        color: Style.formLabelColor
        Layout.fillWidth: true
        Accessible.role: Accessible.Heading
        Accessible.name: text
        Accessible.focusable: popup.imageWriter ? popup.imageWriter.isScreenReaderActive() : false
        focusPolicy: (popup.imageWriter && popup.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
        activeFocusOnTab: popup.imageWriter ? popup.imageWriter.isScreenReaderActive() : false
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: Style.spacingMedium
        Text {
            text: qsTr("Appearance")
            Layout.fillWidth: true
            color: Style.formLabelColor
            font.family: Style.fontFamilyBold
            font.pointSize: Style.fontSizeFormLabel
            font.weight: Style.fontWeightMedium
        }
        ImThemePicker {
            id: appearance
            onSelected: function(mode) { Style.themeMode = mode }
        }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Style.border
    }

    ImAppIconPicker {
        id: iconPicker
        Layout.fillWidth: true
        onSelected: function(key) { Style.iconMode = key }
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 1
        color: Style.border
    }

    // Line up each track with the trailing edge of the appearance picker.
    component SettingsSwitch: ImOptionPill {
        Layout.fillWidth: true
        focusItem.leftPadding: 0
        focusItem.rightPadding: 0
        focusItem.implicitWidth: focusItem.indicator.implicitWidth
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.spacingSmallPlus

        SettingsSwitch {
            id: chkBeep
            text: qsTr("Play sound when finished")
            accessibleDescription: imageWriter.isBeepAvailable()
                ? qsTr("Play an audio notification when the image write process completes")
                : qsTr("Audio notification unavailable - no viable audio player found on this system")
            enabled: imageWriter.isBeepAvailable()
        }

        SettingsSwitch {
            id: chkEject
            text: qsTr("Eject media when finished")
            accessibleDescription: qsTr("Automatically eject the storage device when the write process completes successfully")
        }

        SettingsSwitch {
            id: chkDisableWarnings
            text: qsTr("Disable warnings")
            accessibleDescription: qsTr("Skip confirmation dialogs before writing images (advanced users only)")
            onCheckedChanged: {
                // Don't trigger confirmation dialog during initialization
                if (popup.isInitializing) {
                    return;
                }

                if (checked) {
                    // Confirm before enabling this risky setting
                    confirmDisableWarnings.open();
                }
            }
        }
    }

    // Version display - only shown when window has no decorations (no title bar)
    Text {
        id: versionText
        textFormat: Text.PlainText
        text: qsTr("Version: %1").arg(ImageWriterSingleton.constantVersion())
        font.pointSize: Style.fontSizeCaption
        font.family: Style.fontFamily
        color: Style.textDescriptionColor
        Layout.fillWidth: true
        horizontalAlignment: Text.AlignHCenter
        visible: !ImageWriterSingleton.hasWindowDecorations()
        Layout.bottomMargin: Style.spacingSmall
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.topMargin: Style.spacingSmall
        spacing: Style.spacingSmall

        Item {
            Layout.fillWidth: true
        }

        ImButton {
            id: cancelButton
            text: CommonStrings.cancel
            accessibleDescription: qsTr("Close the options dialog without saving any changes")
            implicitWidth: Math.max(Style.scaled(82), implicitContentWidth + Style.spacingLarge * 2)
            Layout.preferredHeight: Style.scaled(44)
            topInset: 0
            bottomInset: 0
            activeFocusOnTab: true
            onClicked: {
                popup.close();
            }
        }

        ImButtonRed {
            id: saveButton
            text: qsTr("Save")
            accessibleDescription: qsTr("Save the selected options and apply them to ZFlash")
            implicitWidth: Math.max(Style.scaled(82), implicitContentWidth + Style.spacingLarge * 2)
            Layout.preferredHeight: Style.scaled(44)
            topInset: 0
            bottomInset: 0
            activeFocusOnTab: true
            onClicked: {
                popup.applySettings();
                popup.close();
            }
        }
    }

    function initialize() {
        savedTheme = Style.themeMode
        savedIcon = Style.iconMode

        // Set flag to prevent onCheckedChanged handlers from triggering dialogs
        isInitializing = true;

        // (Re)load current settings from ImageWriter so that Cancel discards changes
        // Only enable beep if it's both saved as enabled AND available on this system
        chkBeep.checked = imageWriter.getBoolSetting("beep") && imageWriter.isBeepAvailable();
        chkEject.checked = imageWriter.getBoolSetting("eject");
        // Do not load from QSettings; keep ephemeral
        chkDisableWarnings.checked = popup.wizardContainer ? popup.wizardContainer.disableWarnings : false;

        isInitializing = false;
    }

    function applySettings() {
        savedTheme = Style.themeMode
        imageWriter.setSetting("theme", savedTheme)
        savedIcon = Style.iconMode
        imageWriter.setSetting("appIcon", savedIcon)
        // Only save beep as enabled if it's actually available on this system
        imageWriter.setSetting("beep", chkBeep.checked && imageWriter.isBeepAvailable());
        imageWriter.setSetting("eject", chkEject.checked);
        // Do not persist disable_warnings; set ephemeral flag only
        if (popup.wizardContainer)
            popup.wizardContainer.disableWarnings = chkDisableWarnings.checked;
    }

    onAboutToShow: initialize()
    onAboutToHide: {
        Style.themeMode = savedTheme
        Style.iconMode = savedIcon
    }

    // Confirmation dialog for disabling warnings
    BaseDialog {
        id: confirmDisableWarnings
        objectName: "confirmDisableWarningsDialog"
        parent: popup.contentItem
        anchors.centerIn: parent

        onClosed: {
            // If dialog was closed without confirming, revert the toggle
            if (!confirmAccepted) {
                chkDisableWarnings.checked = false;
            }
            confirmAccepted = false;
        }

        property bool confirmAccepted: false

        // Custom escape handling
        function escapePressed() {
            confirmDisableWarnings.close()
        }

        // Register focus groups when component is ready
        Component.onCompleted: {
            registerFocusGroup("content", function(){ 
                // Only include text elements when screen reader is active (otherwise they're not focusable)
                if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                    return [confirmTitleText, confirmDescriptionText]
                }
                return []
            }, 0)
            registerFocusGroup("buttons", function(){ 
                return [confirmCancelButton, confirmDisableButton] 
            }, 1)
        }

        // Dialog content
        FocusableHeading {
            id: confirmTitleText
            text: qsTr("Disable warnings?")
            font.pointSize: Style.fontSizeHeading
            font.family: Style.fontFamilyBold
            font.weight: Style.fontWeightSemiBold
            color: Style.formLabelColor
            Layout.fillWidth: true
        }

        FocusableText {
            id: confirmDescriptionText
            textFormat: Text.StyledText
            wrapMode: Text.WordWrap
            font.pointSize: Style.fontSizeDescription
            font.family: Style.fontFamily
            color: Style.textDescriptionColor
            Layout.fillWidth: true
            text: qsTr("If you disable warnings, ZFlash will <b>not show confirmation prompts before writing images</b>. You will still be required to <b>type the exact name</b> when selecting a system drive.")
            Accessible.role: Accessible.StaticText
            Accessible.name: text.replace(/<[^>]+>/g, '')  // Strip HTML tags for accessibility
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacingMedium
            Item {
                Layout.fillWidth: true
            }

            ImButton {
                id: confirmCancelButton
                text: CommonStrings.cancel
                accessibleDescription: qsTr("Keep warnings enabled and return to the options dialog")
                activeFocusOnTab: true
                onClicked: confirmDisableWarnings.close()
            }

            ImButtonRed {
                id: confirmDisableButton
                objectName: "confirmDisableWarningsButton"
                text: qsTr("Disable warnings")
                accessibleDescription: qsTr("Disable confirmation prompts before writing images, requiring only exact name entry for system drives")
                activeFocusOnTab: true
                onClicked: {
                    confirmDisableWarnings.confirmAccepted = true;
                    confirmDisableWarnings.close();
                }
            }
        }
    }

}

