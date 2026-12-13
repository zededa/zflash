/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2020 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtQuick.Window
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root
    objectName: "writingStep"

    required property ImageWriter imageWriter
    required property var wizardContainer

    // Saving to an image file instead of writing a drive: nothing is erased
    readonly property bool saving: wizardContainer.saveToFile

    title: root.isWriting || root.isComplete ? "" : qsTr("Review your choices")
    subtitle: root.isWriting || root.isComplete ? ""
              : root.saving ? qsTr("Check the image and file format before you save.")
                            : qsTr("Check the drive name and capacity before you flash.")
    showForwardArrow: !root.isWriting && !root.isComplete
    showNextButton: !root.isVerifying && !root.isFinalising
    nextButtonText: root.isCancelling ? qsTr("Cancelling…")
                  : root.isWriting ? (root.saving ? qsTr("Cancel") : qsTr("Cancel write"))
                  : root.hasFailed ? qsTr("Try again")
                  : root.saving ? qsTr("Save file") : qsTr("Flash drive")
    nextButtonAccessibleDescription: root.isWriting ? qsTr("Stop the current write")
        : root.saving ? qsTr("Save the image file")
        : qsTr("Write the image to the selected drive and erase its data")
    backButtonAccessibleDescription: qsTr("Return to configuration")
    property bool _srcReady: false
    nextButtonEnabled: !root.isCancelling && !root.isComplete && !beginWriteDelay.running &&
                       (root.isWriting || (root._srcReady && imageWriter.readyToWrite()))
    showBackButton: !root.isWriting

    readonly property bool isWriting: {
        var s = ImageWriterSingleton.writeState
        return s === ImageWriterSingleton.Preparing || s === ImageWriterSingleton.Writing ||
               s === ImageWriterSingleton.Verifying || s === ImageWriterSingleton.Finalizing ||
               s === ImageWriterSingleton.Cancelling
    }
    readonly property bool isVerifying: imageWriter.writeState === ImageWriter.Verifying
    readonly property bool isCancelling: imageWriter.writeState === ImageWriter.Cancelling
    readonly property bool isFinalising: imageWriter.writeState === ImageWriter.Finalizing
    readonly property bool isComplete: imageWriter.writeState === ImageWriter.Succeeded
    readonly property bool hasFailed: imageWriter.writeState === ImageWriter.Failed ||
                                      imageWriter.writeState === ImageWriter.Cancelled
    property string errorMessage: ""
    readonly property bool cancelled: imageWriter.writeState === ImageWriter.Cancelled
    property bool skipRequested: false
    property string bottleneckStatus: ""
    property int writeThroughputKBps: 0
    property string operationWarning: ""  // Non-fatal warning message (e.g., sync fallback)
    property bool isIndeterminateProgress: false  // True when we can't determine accurate progress (e.g., gz files >4GB)

    // Disable back while writing (but allow back after failure so user can retry)
    backButtonEnabled: !root.isWriting && !beginWriteDelay.running

    // Keep the skip action away from the Cancel button.
    nextButtonDanger: root.isWriting && !root.isVerifying

    // Progress: percentage (-1 = not known) and a line of detail
    property real progressPercent: -1
    readonly property string phaseLabel: root.hasFailed ? qsTr("Failed")
                                       : root.isCancelling ? qsTr("Cancelling")
                                       : root.isFinalising ? qsTr("Finishing")
                                       : root.isVerifying ? qsTr("Verifying")
                                       : imageWriter.writeState === ImageWriter.Writing ? (root.saving ? qsTr("Saving image") : qsTr("Flashing drive"))
                                       : qsTr("Preparing")

    function showWriteProgress(now, total) {
        if (!root.isWriting)
            return
        if (root.isIndeterminateProgress || total <= 0) {
            root.progressPercent = -1
            progressText.text = (root.saving ? qsTr("%1 written to the file") : qsTr("%1 written to the drive")).arg(imageWriter.formatSize(now))
        } else {
            var progress = (now / total) * 100
            progressBar.value = progress
            root.progressPercent = progress
            progressText.text = (root.saving ? qsTr("%1 of %2 written to the file") : qsTr("%1 of %2 written to the drive"))
                                .arg(imageWriter.formatSize(now)).arg(imageWriter.formatSize(total))
        }
    }

    function showVerifyProgress(now, total) {
        if (!root.isWriting)
            return
        root.operationWarning = ""  // Clear write warnings during verification
        var progress = total > 0 ? (now / total) * 100 : 0
        progressBar.value = progress
        root.progressPercent = progress
        progressText.text = qsTr("%1 of %2 verified").arg(imageWriter.formatSize(now)).arg(imageWriter.formatSize(total))
    }

    function showFinalizing() {
        progressText.text = qsTr("Finishing up…")
        progressBar.value = 100
        root.progressPercent = 100
    }

    readonly property string destination: root.saving ? wizardContainer.saveFilePath
                                                      : wizardContainer.selectedStorageName || CommonStrings.noStorageSelected
    readonly property string destinationDetail: root.saving ? "" : wizardContainer.selectedStorageDetail

    component ReviewRow: ColumnLayout {
        id: row
        required property string label
        required property string value
        required property string iconName
        property string detail: ""
        property alias editButton: editButton
        signal editRequested()
        Layout.fillWidth: true
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Layout.minimumHeight: Style.scaled(94)
            Layout.topMargin: Style.spacingXXSmall
            Layout.bottomMargin: Style.spacingXXSmall
            spacing: Style.spacingSmallPlus

            Rectangle {
                implicitWidth: Style.scaled(38)
                implicitHeight: implicitWidth
                radius: Style.controlBorderRadius
                color: Style.surface2
                ImIcon {
                    anchors.centerIn: parent
                    name: row.iconName
                    color: Style.muted
                    size: Style.scaled(19)
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.spacingXXSmall
                Text {
                    text: row.label
                    color: Style.muted
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                }
                Text {
                    Layout.fillWidth: true
                    text: row.value
                    textFormat: Text.PlainText
                    color: Style.text
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeSm
                    font.weight: Style.fontWeightSemiBold
                    wrapMode: Text.Wrap
                }
                Text {
                    Layout.fillWidth: true
                    visible: row.detail.length > 0
                    text: row.detail
                    textFormat: Text.PlainText
                    color: Style.muted
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    wrapMode: Text.Wrap
                }
            }
            ImButton {
                id: editButton
                text: qsTr("Edit")
                implicitWidth: implicitContentWidth + Style.spacingSmallPlus
                Accessible.name: qsTr("Edit %1").arg(row.label)
                accessibleDescription: row.value + " " + row.detail
                leftPadding: 0
                rightPadding: 0
                background: Rectangle {
                    radius: Style.controlBorderRadius
                    color: editButton.hovered || editButton.visualFocus ? Style.accentSoft : "transparent"
                }
                contentItem: Text {
                    text: editButton.text
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    color: Style.accentText
                    font: editButton.font
                }
                onClicked: row.editRequested()
            }
        }
        Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Style.border }
    }

    content: [
    Flickable {
        id: reviewScroll
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: Math.max(height, reviewContent.implicitHeight)
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ImScrollBar { policy: ScrollBar.AsNeeded }

        ColumnLayout {
            id: reviewContent
            width: reviewScroll.width - (reviewScroll.contentHeight > reviewScroll.height ? Style.scrollBarWidth + Style.spacingTiny : 0)
            y: progressLayout.visible ? Math.max(0, (reviewScroll.height - implicitHeight) / 2) : 0
            spacing: Style.spacingMedium

            ColumnLayout {
                id: summaryLayout
                Layout.fillWidth: true
                spacing: 0
                visible: !root.isWriting && !root.isComplete
                enabled: !beginWriteDelay.running

                Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Style.border }

                ReviewRow {
                    id: osLabel
                    label: qsTr("Image")
                    iconName: "file"
                    readonly property var nameParts: root.wizardContainer.useLocalImage
                                                     ? [root.wizardContainer.selectedOsName]
                                                     : root.wizardContainer.selectedOsName.split(" · ")
                    value: nameParts[0] || CommonStrings.noImageSelected
                    detail: nameParts.slice(1).join(" · ")
                    onEditRequested: root.wizardContainer.jumpToStep(root.wizardContainer.stepEveVersion)
                }
                ReviewRow {
                    id: storageLabel
                    label: qsTr("Destination")
                    iconName: root.saving ? "folder" : "usb"
                    value: root.destination
                    detail: root.destinationDetail
                    onEditRequested: root.wizardContainer.jumpToStep(root.wizardContainer.stepStorageSelection)
                }
                ReviewRow {
                    id: configLabel
                    label: qsTr("Configuration")
                    iconName: "sliders"
                    readonly property var settings: root.wizardContainer.eveConfigSummary().split(" · ")
                    value: settings[0]
                    detail: settings.slice(1).join(" · ")
                    onEditRequested: root.wizardContainer.jumpToStep(root.wizardContainer.stepEveCustomization)
                }
            }

            // What happens next, before the write starts
            ImBanner {
                Layout.fillWidth: true
                kind: root.saving ? "info" : "err"
                textFormat: Text.PlainText
                visible: !root.isWriting && !root.isComplete && !root.hasFailed
                text: root.saving ? qsTr("Saving replaces an existing file at this location.")
                                  : qsTr("Flashing will erase %1 (%2).").arg(root.destination).arg(root.destinationDetail)
            }

            RowLayout {
                Layout.fillWidth: true
                visible: summaryLayout.visible && root.wizardContainer.targetDisks.length > 0
                ImBanner {
                    Layout.fillWidth: true
                    kind: "warn"
                    textFormat: Text.PlainText
                    text: qsTr("When the installer boots, it will erase %1 on the target device.").arg(root.wizardContainer.targetDisks)
                }
                ImButton {
                    id: editInstallation
                    text: qsTr("Edit installation")
                    enabled: !beginWriteDelay.running
                    onClicked: root.wizardContainer.showInstallation()
                }
            }

            // For people who take the ISO to a network boot server: what carries
            // over, what is set there, and the one thing that gets replaced. Only
            // when an installer ISO is saved as a file, never when writing a drive.
            ImCard {
                Layout.fillWidth: true
                padding: Style.spacingSmallPlus
                spacing: Style.spacingXSmall
                visible: root.saving && root.wizardContainer.eveIsIsoImage
                         && root.wizardContainer.saveVariant !== "nettar"
                         && !root.isWriting && !root.isComplete && !root.hasFailed

                Text {
                    text: qsTr("With EVE Netboot Installer")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    font.weight: Style.fontWeightSemiBold
                    color: Style.text
                    Layout.fillWidth: true
                    Accessible.role: Accessible.Heading
                }
                Repeater {
                    model: [
                        { tone: "ok",
                          text: qsTr("Carried over: everything under Configuration, including proxy and inspection certificates.") },
                        { tone: "muted",
                          text: qsTr("Set in its boot menu: disks, soft serial, console and reboot. An ISO cannot hold these.") },
                        { tone: "warn",
                          text: qsTr("Leave its Controller setting empty: a value there replaces the controller set here.") }
                    ]
                    RowLayout {
                        id: netbootLine
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Style.spacingSmall
                        // A text marker clips with its line on the software renderer.
                        Text {
                            text: netbootLine.modelData.tone === "ok" ? "✓"
                                : netbootLine.modelData.tone === "warn" ? "!" : "•"
                            Layout.preferredWidth: Style.scaled(15)
                            Layout.alignment: Qt.AlignTop
                            horizontalAlignment: Text.AlignHCenter
                            font.pixelSize: Style.scaled(14)
                            font.weight: Style.fontWeightSemiBold
                            color: netbootLine.modelData.tone === "ok" ? Style.ok
                                 : netbootLine.modelData.tone === "warn" ? Style.warn : Style.muted
                            Accessible.ignored: true
                        }
                        Text {
                            text: netbootLine.modelData.text
                            font.family: Style.fontFamily
                            font.pointSize: Style.fontSizeDescription
                            color: Style.text
                            wrapMode: Text.WordWrap
                            Layout.fillWidth: true
                        }
                    }
                }
            }

            ColumnLayout {
                id: progressLayout
                Layout.fillWidth: true
                Layout.maximumWidth: Style.scaled(490)
                Layout.alignment: Qt.AlignHCenter
                spacing: Style.spacingSmallPlus
                visible: root.isWriting || root.isComplete

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: root.isComplete ? (root.saving ? qsTr("Save complete") : qsTr("Write complete")) : root.phaseLabel
                    font.family: Style.fontFamily
                    font.pixelSize: Style.scaled(30)
                    font.weight: Style.fontWeightSemiBold
                    font.letterSpacing: -0.8
                    color: Style.text
                    Accessible.role: Accessible.Heading
                }

                Text {
                    Layout.fillWidth: true
                    text: root.destination + (root.destinationDetail ? " · " + root.destinationDetail : "")
                    textFormat: Text.PlainText
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    color: Style.muted
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeSm
                }

                RowLayout {
                    visible: root.isWriting
                    Layout.fillWidth: true
                    Layout.topMargin: Style.spacingMedium
                    spacing: Style.spacingSmallPlus

                    ImProgressBar {
                        id: progressBar
                        Layout.fillWidth: true
                        value: 0
                        from: 0
                        to: 100
                        indeterminate: (root.isIndeterminateProgress && !root.isVerifying && !root.isFinalising)
                                       || imageWriter.writeState === ImageWriter.Preparing
                                       || root.isCancelling
                        fillColor: root.isVerifying ? Style.progressBarVerifyForegroundColor : Style.progressBarWritingForegroundColor
                        visible: root.isWriting
                        Accessible.role: Accessible.ProgressBar
                        Accessible.name: qsTr("Write progress")
                        Accessible.description: progressText.text
                    }

                    Text {
                        id: percentText
                        visible: root.progressPercent >= 0 && !progressBar.indeterminate
                        text: qsTr("%1%").arg(Math.round(root.progressPercent))
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeMd
                        font.weight: Style.fontWeightSemiBold
                        color: Style.text
                        Accessible.ignored: true
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.bottomMargin: Style.spacingTiny
                    visible: root.isWriting && !root.isCancelling && !root.isFinalising
                    Repeater {
                        model: [qsTr("Prepare"), root.saving ? qsTr("Save") : qsTr("Flash"), qsTr("Verify")]
                        Text {
                            required property int index
                            required property string modelData
                            readonly property bool current: index === (root.isVerifying ? 2
                                                                  : root.imageWriter.writeState === ImageWriter.Preparing ? 0 : 1)
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            horizontalAlignment: index === 0 ? Text.AlignLeft : index === 1 ? Text.AlignHCenter : Text.AlignRight
                            text: modelData
                            font.family: Style.fontFamily
                            font.pointSize: Style.fontSizeDescription
                            font.weight: current ? Style.fontWeightSemiBold : Style.fontWeightMedium
                            color: current ? Style.accentText : Style.muted
                            Accessible.ignored: true
                        }
                    }
                }

                Text {
                    id: progressText
                    text: qsTr("Starting write process...")
                    font.pointSize: Style.fontSizeDescription
                    font.family: Style.fontFamily
                    font.weight: Style.fontWeightMedium
                    color: Style.muted
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: Style.spacingXSmall
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Accessible.role: Accessible.StatusBar
                    Accessible.name: root.phaseLabel + (percentText.visible ? " " + percentText.text : "") + ". " + text
                    Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                    focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
                    activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.saving && root.isWriting
                    text: qsTr("Do not disconnect the storage device.")
                    horizontalAlignment: Text.AlignHCenter
                    color: Style.muted
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    wrapMode: Text.WordWrap
                }

                ImButton {
                    id: skipButton
                    Layout.alignment: Qt.AlignHCenter
                    visible: root.isVerifying
                    enabled: !root.skipRequested
                    text: qsTr("Skip verification")
                    accessibleDescription: qsTr("Finish without checking the written image")
                    onClicked: {
                        root.skipRequested = true
                        root.imageWriter.skipCurrentVerification()
                    }
                }

                Text {
                    id: bottleneckText
                    text: root.writeThroughputKBps > 0
                          ? root.bottleneckStatus + " (" + Math.round(root.writeThroughputKBps / 1024) + " MB/s)"
                          : root.bottleneckStatus
                    font.pointSize: Style.fontSizeDescription
                    font.family: Style.fontFamily
                    color: Style.muted
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    visible: root.isWriting && root.bottleneckStatus !== ""
                }

                // Operation warning (e.g., sync fallback due to slow device)
                ImBanner {
                    id: operationWarningText
                    Layout.fillWidth: true
                    kind: "warn"
                    text: root.operationWarning
                    visible: root.isWriting && root.operationWarning !== ""
                }
            }

            // Error box — shown when write fails so the message isn't lost
            Rectangle {
                id: errorBox
                Layout.fillWidth: true
                color: Style.errBg
                border.color: Style.errBorder
                border.width: 1
                radius: Style.sectionBorderRadius
                implicitHeight: errorColumn.implicitHeight + Style.cardPadding * 2
                visible: root.hasFailed && root.errorMessage.length > 0
                onVisibleChanged: if (visible) Qt.callLater(function() {
                    reviewScroll.contentY = Math.max(0, reviewScroll.contentHeight - reviewScroll.height)
                })

                ColumnLayout {
                    id: errorColumn
                    anchors {
                        left: parent.left; right: parent.right
                        top: parent.top
                        margins: Style.cardPadding
                    }
                    spacing: Style.spacingTiny

                    RowLayout {
                        spacing: Style.spacingTiny
                        ImIcon { name: "x-circle"; color: Style.err; size: Style.scaled(18) }
                        Text {
                            text: root.cancelled ? qsTr("Write interrupted") : qsTr("Write failed")
                            font.pointSize: Style.fontSizeFormLabel
                            font.family: Style.fontFamily
                            font.weight: Style.fontWeightSemiBold
                            color: Style.err
                            Layout.fillWidth: true
                        }
                    }
                    Text {
                        text: root.errorMessage
                        font.pointSize: Style.fontSizeDescription
                        font.family: Style.fontFamily
                        color: Style.text
                        linkColor: Style.accentText
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                    }
                    Text {
                        text: qsTr("Edit your choices above or try again.")
                        font.pointSize: Style.fontSizeDescription
                        font.family: Style.fontFamily
                        color: Style.muted
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                }
            }
        }
    }
    ]

    // Handle next button clicks based on current state
    onNextClicked: {
        if (root.isWriting) {
            if (!root.isVerifying && !root.isFinalising && !root.isCancelling)
                imageWriter.cancelWrite()
            return
        }
        if (root.isComplete || !wizardContainer.checkReview()) return
        // Retry always reconfirms a drive after an interrupted write.
        if (root.saving || (wizardContainer.disableWarnings && !root.hasFailed))
            beginWriteDelay.start()
        else
            confirmDialog.open()
    }

    function onFinalizing() {
        root.showFinalizing()
    }

    // Confirmation dialog
    BaseDialog {
        id: confirmDialog
        objectName: "confirmWriteDialog"
        parent: root.Window.window ? root.Window.window.overlayRootItem : undefined
        anchors.centerIn: parent

        width: Math.min(maxDialogWidth, Style.scaled(466))

        property bool allowAccept: false
        property int countdown: 2

        // Custom escape handling
        function escapePressed() {
            confirmDialog.close()
        }

        // Register focus groups when component is ready
        Component.onCompleted: {
            registerFocusGroup("warning", function(){ 
                // Only include warning texts when screen reader is active (otherwise they're not focusable)
                if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                    return [warningText, permanentText]
                }
                return []
            }, 0)
            registerFocusGroup("buttons", function(){ 
                return confirmDialog.allowAccept ? [cancelButton, acceptBtn] : [cancelButton]
            }, 1)
        }

        onOpened: {
            // If a screen reader is active, bypass the timer - screen reader users
            // need time to hear the content, not wait for a visual countdown
            if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                allowAccept = true
                countdown = 0
                rebuildFocusOrder()
                focusInitialItem()
            } else {
                allowAccept = false
                countdown = 2
                confirmDelay.start()
            }
        }
        onClosed: {
            confirmDelay.stop()
            allowAccept = false
            countdown = 2
        }

        // Dialog content - now using BaseDialog's contentLayout
        FocusableHeading {
            id: warningText
            text: qsTr("Erase %1?").arg(wizardContainer.selectedStorageName || qsTr("the storage device"))
            textFormat: Text.PlainText
            font.pointSize: Math.round(20 * Style.fontScale)
            font.family: Style.fontFamilyBold
            font.weight: Style.fontWeightSemiBold
            color: Style.text
            wrapMode: Text.Wrap
            Layout.fillWidth: true
            Accessible.ignored: false
        }

        FocusableText {
            id: permanentText
            text: (root.destinationDetail ? root.destinationDetail + "\n\n" : "")
                  + qsTr("Flashing this drive will permanently erase all its data. This cannot be undone.")
                  + (wizardContainer.targetDisks.length ? "\n\n" + qsTr("When the installer boots, it will also erase %1 on the target device.").arg(wizardContainer.targetDisks) : "")
            textFormat: Text.PlainText
            font.pointSize: Style.fontSizeFormLabel
            font.family: Style.fontFamilyBold
            color: Style.formLabelColor
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Accessible.ignored: false
        }

        RowLayout {
            id: confirmButtonRow
            Layout.fillWidth: true
            Layout.topMargin: Style.spacingSmall
            spacing: Style.spacingMedium
            Item { Layout.fillWidth: true }

            ImButton {
                id: cancelButton
                objectName: "confirmWriteCancelButton"
                text: CommonStrings.cancel
                topInset: 0
                bottomInset: 0
                font.capitalization: Font.MixedCase
                font.weight: Style.fontWeightSemiBold
                leftPadding: Style.spacingMedium
                rightPadding: Style.spacingMedium
                Layout.preferredHeight: Style.scaled(44)
                accessibleDescription: qsTr("Cancel and return to the write summary without erasing the storage device")
                activeFocusOnTab: true
                onClicked: confirmDialog.close()
            }

            ImButtonRed {
                id: acceptBtn
                text: confirmDialog.allowAccept ? qsTr("Erase and flash") : qsTr("Erase and flash (%1)").arg(confirmDialog.countdown)
                destructive: true
                topInset: 0
                bottomInset: 0
                font.capitalization: Font.MixedCase
                font.weight: Style.fontWeightSemiBold
                leftPadding: Style.spacingMedium
                rightPadding: Style.spacingMedium
                Layout.preferredHeight: Style.scaled(44)
                accessibleDescription: qsTr("Confirm erasure and begin writing the image to the storage device")
                enabled: confirmDialog.allowAccept
                activeFocusOnTab: true
                onClicked: {
                    confirmDialog.close()
                    beginWriteDelay.start()
                }
            }
        }
    }

    // Delay accept for 2 seconds - moved outside dialog content
    Timer {
        id: confirmDelay
        interval: 1000
        running: false
        repeat: true
        onTriggered: {
            confirmDialog.countdown--
            if (confirmDialog.countdown <= 0) {
                confirmDelay.stop()
                confirmDialog.allowAccept = true
                // Rebuild focus order now that buttons are visible, then move
                // focus onto Cancel so Tab/Enter work without a mouse click.
                confirmDialog.rebuildFocusOrder()
                confirmDialog.focusInitialItem()
            }
        }
    }

    // Defer starting the write slightly until after the dialog has fully closed,
    // to avoid OS authentication prompts being cancelled by focus changes.
    Timer {
        id: beginWriteDelay
        objectName: "beginWriteDelayTimer"
        interval: 300
        running: false
        repeat: false
        onTriggered: {
            if (wizardContainer.currentStep !== wizardContainer.stepWriting || !wizardContainer.checkReview())
                return
            imageWriter.resetWriteState()
            root.skipRequested = false
            reviewScroll.contentY = 0
            // Ensure our window regains focus before elevating privileges
            root.forceActiveFocus()
            root.bottleneckStatus = ""
            root.writeThroughputKBps = 0
            root.operationWarning = ""
            root.errorMessage = ""
            // Check if extract size is known upfront (e.g., gz files can't reliably store sizes >4GB)
            root.isIndeterminateProgress = !ImageWriterSingleton.isExtractSizeKnown()
            progressText.text = qsTr("Starting write process...")
            progressBar.value = 0
            root.progressPercent = -1
            imageWriter.startWrite()
        }
    }

    // What was last spoken, so a percentage crawling from 41 to 42 does not
    // interrupt whatever is being read. Reset when the phase changes, so
    // verification starts announcing again from its own beginning.
    property int lastSpokenDecile: -1
    property int lastSpokenBlock: -1
    property string lastSpokenPhase: ""

    // Decides what to announce for this phase and percentage, and remembers
    // it. Returns "" when there is nothing new to say. Kept apart from the
    // speaking so a test can walk a run of percentages through it.
    function progressAnnouncement(phase, percent) {
        if (phase !== root.lastSpokenPhase) {
            root.lastSpokenPhase = phase
            root.lastSpokenDecile = -1
            root.lastSpokenBlock = -1
        }
        // Not bounded at a hundred. It used to be, which meant that on a run
        // whose total was understated the label said 200% and the screen
        // reader said a hundred -- the one user who could not see the label
        // was the one told nothing was wrong.
        var shown = Math.max(0, Math.round(percent))
        var decile = Math.floor(shown / 10)
        if (decile === root.lastSpokenDecile)
            return ""
        root.lastSpokenDecile = decile
        return phase === "verify" ? qsTr("Verifying, %1 percent").arg(shown)
                                  : qsTr("Writing, %1 percent").arg(shown)
    }

    // The same, for a write whose total is not known -- a gzip over 4 GB
    // says nothing about its size, so there is no percentage to count and
    // the milestones are megabytes instead.
    function bytesAnnouncement(megabytes) {
        if (root.lastSpokenPhase !== "bytes") {
            root.lastSpokenPhase = "bytes"
            root.lastSpokenDecile = -1
            root.lastSpokenBlock = -1
        }
        var block = Math.floor(Math.max(0, megabytes) / 256)
        if (block === root.lastSpokenBlock)
            return ""
        root.lastSpokenBlock = block
        return qsTr("Writing, %1 megabytes written").arg(Math.round(megabytes))
    }

    // Whether this run has already said the total was wrong.
    property bool overrunReported: false

    // A percentage past a hundred means the declared size was wrong.
    //
    // It is only ever shown when the size was called reliable -- an xz index,
    // a zstd frame header, a raw file's own length, or an archive's declared
    // total. The one format that cannot be trusted is already excluded: gzip
    // records the original size modulo 4 GiB, so imagesizeparser refuses it
    // as a divisor and the step counts megabytes instead. So an overrun here
    // is not a limitation, it is one of those four being wrong.
    //
    // Which is why it is shown rather than clamped. It is the only sign
    // anybody gets, and a figure nobody sees is a figure nobody reports -- so
    // the label keeps it, the announcement says the same number, and both
    // figures go to the log once per run for whoever reads the report. The
    // bar is the one thing that cannot follow: it has a range, and above it
    // it simply sits full.
    function percentageOf(now, total) {
        if (!(total > 0))
            return 0
        var percent = (now / total) * 100
        if (percent > 100 && !root.overrunReported) {
            root.overrunReported = true
            console.warn("write progress past 100%: " + now
                         + " bytes written against a declared total of " + total
                         + " -- the image is larger than its container said")
        }
        return percent
    }

    function speak(message) {
        if (message && message.length > 0
                && ImageWriterSingleton.screenReaderActive)
            ImageWriterSingleton.announceToScreenReader(message)
    }

    function onDownloadProgress(now, total) {
        // Download progress is tracked for performance stats but not shown in UI
        // (the write progress is more accurate as it reflects actual data written to disk)
    }

    function onWriteProgress(now, total) {
        root.showWriteProgress(now, total)
    }

    function onVerifyProgress(now, total) {
        root.showVerifyProgress(now, total)
    }

    function onPreparationStatusUpdate(msg) {
        if (root.isWriting) {
            progressText.text = msg
            // These are the steps before any percentage exists -- mounting,
            // unmounting, asking for authorisation -- and they are where a
            // run appears to have stopped if nothing says otherwise.
            root.speak(msg)
        }
    }

    // Update isWriting state when write completes
    Connections {
        target: imageWriter

        function onWriteProgress(now, total) {
            root.showWriteProgress(now, total)
        }

        function onVerifyProgress(now, total) {
            root.showVerifyProgress(now, total)
        }

        function onPreparationStatusUpdate(msg) {
            if (root.isWriting) {
                progressText.text = msg
            }
        }

        function onSuccess() {
            progressText.text = qsTr("Write completed successfully!")
            wizardContainer.nextStep()
        }

        function onError(msg) {
            root.errorMessage = msg
            progressText.text = qsTr("Write failed")
        }

        function onCancelled() {
            root.errorMessage = root.saving
                    ? qsTr("The export stopped. Choose a destination or try again.")
                    : qsTr("This drive may be incomplete. Flash it again before using it.")
        }

        function onFinalizing() {
            if (root.isWriting) {
                root.showFinalizing()
            }
        }

        function onBottleneckStatusChanged(status, throughputKBps) {
            root.bottleneckStatus = status
            root.writeThroughputKBps = throughputKBps
        }

        function onOperationWarning(message) {
            root.operationWarning = message
        }
    }
    
    // Focus management - rebuild when visibility changes between phases
    onIsWritingChanged: {
        rebuildFocusOrder()
        // A new run has nothing reported against it yet.
        if (root.isWriting)
            root.overrunReported = false
    }
    onIsCompleteChanged: rebuildFocusOrder()
    onIsVerifyingChanged: Qt.callLater(rebuildFocusOrder)
    
    Component.onCompleted: {
        // Configure image source and EVE config whenever this step is shown
        var cfg = root.wizardContainer
        if (cfg.useLocalImage && cfg.eveLocalImagePath.length > 0) {
            root.imageWriter.setSrc(root.imageWriter.localFileUrl(cfg.eveLocalImagePath))
        } else if (cfg.eveDownloadUrl.length > 0) {
            // Use the URL, sizes and checksum resolved by EveVersionStep from the
            // EVE-OS release list. The download size is the size of the file. It only equals the size of
            // the image written to the device for uncompressed assets (.raw / .iso).
            // For compressed assets (.raw.zst, legacy .img) the extracted size is
            // the list's extract_size, or what EveVersionStep read from the file's
            // header if the list has none (eveImageSize), or 0
            // ("unknown") if that was not possible — never the compressed size, which
            // the writer would reject as "not a multiple of 512 bytes". With a known
            // size the writer refuses drives that are too small before touching them
            // and can show a percentage. The written image is checked against
            // the list's SHA-256 when it has one.
            var extractSize = cfg.eveIsCompressedImage ? cfg.eveImageSize : cfg.eveDownloadSize
            root.imageWriter.setSrc(cfg.eveDownloadUrl,
                                    cfg.eveDownloadSize, extractSize,
                                    cfg.eveImageSha256, false, "EVE-OS", cfg.selectedOsName)
        } else if (cfg.eveVersion.length > 0) {
            // Fallback: construct URL from version/arch/hv/platform
            var assetName = cfg.eveArch + "." + cfg.eveHypervisor + "." + cfg.evePlatform + ".installer.raw"
            var dlUrl = "https://github.com/lf-edge/eve/releases/download/" + cfg.eveVersion + "/" + assetName
            root.imageWriter.setSrc(dlUrl, 0, 0, "", false, "EVE-OS", cfg.selectedOsName)
        }
        // For an installer ISO the writer puts the configuration into the
        // ISO's config.img and leaves out what an ISO cannot take
        root.imageWriter.setEveConfig(cfg.eveConfig)
        root._srcReady = true    // unblock the Write button binding

        // Register summary section as first focus group
        registerFocusGroup("summary", function() {
            return summaryLayout.visible ? [osLabel.editButton, storageLabel.editButton, configLabel.editButton, editInstallation] : []
        }, 0)
        
        // Register progress section (when writing/complete)
        registerFocusGroup("progress", function() {
            var items = []
            if (progressLayout.visible) {
                // Only include progress text when screen reader is active
                if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                    items.push(progressText)
                }
                if (skipButton.visible) items.push(skipButton)
                // Always include progress bar when visible (during writing)
                if (progressBar.visible) {
                    items.push(progressBar)
                }
            }
            return items
        }, 0)
        
        // Let WizardStepBase handle initial focus (title first)
        // Ensure focus order is built when component completes
        Qt.callLater(function() {
            rebuildFocusOrder()
        })
    }
}
