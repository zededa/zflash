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

    title: root.saving ? qsTr("Save image") : qsTr("Write image")
    subtitle: {
        if (root.isWriting) {
            return root.saving ? qsTr("Saving in progress.")
                               : qsTr("Writing in progress. Do not disconnect the storage device.")
        } else if (root.isComplete) {
            return root.saving ? qsTr("Save complete") : qsTr("Write complete")
        } else {
            return root.saving ? qsTr("Review your choices, then save the image file.")
                               : qsTr("Review your choices, then write the image to the storage device.")
        }
    }
    nextButtonText: {
        if (root.isWriting) {
            // Show specific cancel text based on write state
            if (ImageWriterSingleton.writeState === ImageWriterSingleton.Verifying) {
                return qsTr("Skip verification")
            } else {
                return root.saving ? qsTr("Cancel") : qsTr("Cancel write")
            }
        } else if (root.isComplete) {
            return CommonStrings.continueText
        } else {
            return root.saving ? qsTr("Save") : qsTr("Write")
        }
    }
    nextButtonAccessibleDescription: {
        if (root.isWriting) {
            if (ImageWriterSingleton.writeState === ImageWriterSingleton.Verifying) {
                return qsTr("Skip verification and finish the write process")
            } else {
                return qsTr("Cancel the write operation and return to the summary")
            }
        } else if (root.isComplete) {
            return qsTr("Continue to the completion screen")
        } else {
            return root.saving ? qsTr("Begin saving the image file.")
                               : qsTr("Begin writing the image to the storage device. All existing data will be erased.")
        }
    }
    backButtonAccessibleDescription: qsTr("Return to previous customization step")
    // _srcReady is set true in Component.onCompleted after setSrc() — this makes the
    // nextButtonEnabled binding re-evaluate once the image source is configured.
    property bool _srcReady: false
    nextButtonEnabled: root.isWriting || root.isComplete || (root.hasFailed ? false : (!beginWriteDelay.running && root._srcReady && imageWriter.readyToWrite()))
    showBackButton: true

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
    property string bottleneckStatus: ""
    property int writeThroughputKBps: 0
    property string operationWarning: ""  // Non-fatal warning message (e.g., sync fallback)
    property bool isIndeterminateProgress: false  // True when we can't determine accurate progress (e.g., gz files >4GB)

    // Disable back while writing (but allow back after failure so user can retry)
    backButtonEnabled: !root.isWriting

    // The red outline is for stopping a write, not for skipping verification
    nextButtonDanger: root.isWriting && !root.isVerifying

    // Progress shown in the card: percentage (-1 = not known) and a line of detail
    property real progressPercent: -1
    readonly property string phaseLabel: root.hasFailed ? qsTr("Failed")
                                       : root.isCancelling ? qsTr("Cancelling")
                                       : root.isFinalising ? qsTr("Finishing")
                                       : root.isVerifying ? qsTr("Verifying")
                                       : imageWriter.writeState === ImageWriter.Writing ? qsTr("Writing")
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

    component CardHeading: Text {
        font.family: Style.fontFamily
        font.pointSize: Style.fontSizeCaption
        font.weight: Style.fontWeightSemiBold
        font.letterSpacing: 1.1
        font.capitalization: Font.AllUppercase
        color: Style.muted
    }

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

    // Content
    content: [
    ColumnLayout {
        anchors.fill: parent
        spacing: Style.spacingSmallPlus

        // Summary: stays visible while writing, so it is always clear what goes where
        ImCard {
            id: summaryLayout
            Layout.fillWidth: true
            padding: 0
            spacing: 0

            CardHeading {
                id: summaryHeading
                text: qsTr("Summary")
                Layout.leftMargin: Style.cardPadding
                Layout.topMargin: Style.spacingSmallPlus
                Layout.bottomMargin: Style.spacingSmallPlus
                Accessible.role: Accessible.Heading
                Accessible.name: text
                Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
                activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
            }

            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: Style.border }

            GridLayout {
                id: summaryGrid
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
                    Accessible.name: text + ": " + (wizardContainer.selectedOsName || CommonStrings.noImageSelected)
                }

                MarqueeText {
                    id: osValue
                    text: wizardContainer.selectedOsName || CommonStrings.noImageSelected
                    font.pointSize: Style.fontSizeFormLabel
                    font.family: Style.fontFamily
                    color: Style.text
                    Layout.fillWidth: true
                    Accessible.ignored: true  // Read as part of the label
                }

                SummaryLabel {
                    id: storageLabel
                    text: root.saving ? qsTr("Save to") : qsTr("Storage")
                    Accessible.name: text + ": " + storageValue.text
                }

                MarqueeText {
                    id: storageValue
                    text: root.saving ? wizardContainer.saveFilePath
                                      : (wizardContainer.selectedStorageName || CommonStrings.noStorageSelected)
                    font.pointSize: Style.fontSizeFormLabel
                    font.family: Style.fontFamily
                    color: Style.text
                    Layout.fillWidth: true
                    Accessible.ignored: true  // Read as part of the label
                }

                SummaryLabel {
                    id: configLabel
                    text: qsTr("Configuration")
                    Accessible.name: text + ": " + configValue.text
                }

                Text {
                    id: configValue
                    text: root.wizardContainer.eveConfigSummary()
                    font.pointSize: Style.fontSizeFormLabel
                    font.family: Style.fontFamily
                    color: Style.text
                    wrapMode: Text.WordWrap
                    maximumLineCount: 6
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    Accessible.ignored: true  // Read as part of the label
                }
            }
        }

        // What happens next, before the write starts
        ImBanner {
            Layout.fillWidth: true
            kind: "neutral"
            visible: !root.isWriting && !root.isComplete && !root.hasFailed
            text: root.saving ? qsTr("Nothing is erased. A file of the same name is replaced.")
                              : qsTr("Writing erases everything on the storage device.")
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
                    { icon: "check", tone: "ok",
                      text: qsTr("Carried over: everything under Configuration, including proxy and inspection certificates.") },
                    { icon: "sliders", tone: "muted",
                      text: qsTr("Set in its boot menu: disks, soft serial, console and reboot. An ISO cannot hold these.") },
                    { icon: "alert", tone: "warn",
                      text: qsTr("Leave its Controller setting empty: a value there replaces the controller set here.") }
                ]
                RowLayout {
                    id: netbootLine
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: Style.spacingSmall
                    ImIcon {
                        name: netbootLine.modelData.icon
                        size: Style.scaled(15)
                        color: netbootLine.modelData.tone === "ok" ? Style.ok
                             : netbootLine.modelData.tone === "warn" ? Style.warn : Style.muted
                        Layout.alignment: Qt.AlignTop
                        Layout.topMargin: Style.scaled(1)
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

        // Progress card
        ImCard {
            id: progressLayout
            Layout.fillWidth: true
            spacing: Style.spacingSmallPlus
            visible: root.isWriting || root.isComplete

            RowLayout {
                Layout.fillWidth: true
                spacing: Style.spacingMedium

                ColumnLayout {
                    spacing: Style.spacingXXSmall

                    CardHeading { text: root.phaseLabel }

                    Text {
                        id: percentText
                        // No number while the size is unknown or nothing is being counted
                        visible: root.progressPercent >= 0 && !progressBar.indeterminate
                        text: qsTr("%1%").arg(Math.round(root.progressPercent))
                        font.family: Style.fontFamily
                        font.pointSize: Math.round(Style.fontSizeTitle * 1.35)
                        font.weight: Style.fontWeightSemiBold
                        font.letterSpacing: -0.6
                        color: Style.text
                        Accessible.ignored: true
                    }
                }

                Text {
                    id: progressText
                    text: qsTr("Starting write process...")
                    font.pointSize: Style.fontSizeFormLabel
                    font.family: Style.fontFamily
                    font.weight: Style.fontWeightMedium
                    color: Style.text
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignBottom
                    Layout.bottomMargin: Style.spacingXSmall
                    horizontalAlignment: Text.AlignRight
                    wrapMode: Text.WordWrap
                    Accessible.role: Accessible.StatusBar
                    Accessible.name: root.phaseLabel + (percentText.visible ? " " + percentText.text : "") + ". " + text
                    Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                    focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
                    activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
                }
            }

            ImProgressBar {
                id: progressBar
                objectName: "writeProgressBar"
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
                // The description is the only place the figure can go: the
                // attached Accessible object carries no value, minimum or
                // maximum in Qt 6.11, so the role is all a reader gets from
                // the bar itself. Navigating to it reads the percentage from
                // here; hearing it without navigating is what the
                // announcements below are for.
                Accessible.description: progressText.text
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Style.spacingTiny
                visible: root.isWriting

                // The stages of a write; the current one is highlighted
                ImPill {
                    text: qsTr("1 Write")
                    readonly property bool done: root.isVerifying || root.isFinalising
                    kind: done ? "ok" : (imageWriter.writeState === ImageWriter.Writing || imageWriter.writeState === ImageWriter.Preparing) ? "neutral" : "plain"
                    iconName: done ? "check" : ""
                }
                ImPill {
                    text: qsTr("2 Verify")
                    readonly property bool done: root.isFinalising
                    kind: done ? "ok" : root.isVerifying ? "neutral" : "plain"
                    iconName: done ? "check" : ""
                }
                ImPill {
                    text: qsTr("3 Finish")
                    kind: root.isFinalising ? "neutral" : "plain"
                }

                // Bottleneck status indicator - shows what's limiting progress
                Text {
                    id: bottleneckText
                    text: {
                        if (root.bottleneckStatus !== "") {
                            if (root.writeThroughputKBps > 0) {
                                return root.bottleneckStatus + " (" + Math.round(root.writeThroughputKBps / 1024) + " MB/s)"
                            }
                            return root.bottleneckStatus
                        }
                        return ""
                    }
                    font.pointSize: Style.fontSizeDescription
                    font.family: Style.fontFamily
                    color: Style.muted
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideLeft
                    visible: root.bottleneckStatus !== ""
                }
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
                        text: qsTr("Write failed")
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
                    textFormat: Text.StyledText
                }
                Text {
                    text: qsTr("Press Back to return and try again.")
                    font.pointSize: Style.fontSizeDescription
                    font.family: Style.fontFamily
                    color: Style.muted
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                }
            }
        }

        Item { Layout.fillHeight: true }
    }
    ]

    // Handle next button clicks based on current state
    onNextClicked: {
        if (root.isWriting) {
            // If we're in verification phase, skip verification and let write complete successfully
            if (ImageWriterSingleton.writeState === ImageWriterSingleton.Verifying) {
                ImageWriterSingleton.skipCurrentVerification()
            } else {
                // Cancel the actual write operation
                progressText.text = qsTr("Stopping the write…")
                imageWriter.cancelWrite()
            }
        } else if (!root.isComplete) {
            // The confirmation is about erasing a drive; saving a file erases
            // nothing. If warnings are disabled, skip it as well.
            if (root.saving || wizardContainer.disableWarnings) {
                beginWriteDelay.start()
            } else {
                // Open confirmation dialog before starting
                confirmDialog.open()
            }
        } else {
            // Writing is complete, advance to next step
            wizardContainer.nextStep()
        }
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

        // Override height with maximum constraint to prevent excessive height, but allow natural sizing
        height: Math.min(400, contentLayout ? (contentLayout.implicitHeight + Style.cardPadding * 2) : 200)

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
                // Only include buttons when they're visible (after allowAccept becomes true)
                return confirmDialog.allowAccept ? [cancelButton, acceptBtn] : []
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
            text: qsTr("You are about to ERASE all data on: %1").arg(root.wizardContainer.selectedStorageName || qsTr("the storage device"))
            font.pointSize: Style.fontSizeHeading
            font.family: Style.fontFamilyBold
            font.weight: Style.fontWeightSemiBold
            color: Style.formLabelErrorColor
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Accessible.ignored: false
        }

        FocusableText {
            id: permanentText
            text: qsTr("This action is PERMANENT and CANNOT be undone.")
            font.pointSize: Style.fontSizeFormLabel
            font.family: Style.fontFamilyBold
            color: Style.formLabelColor
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
            Accessible.ignored: false
        }

        Text {
            id: waitText
            textFormat: Text.PlainText
            text: qsTr("Please wait... %1").arg(confirmDialog.countdown)
            font.pointSize: Style.fontSizeFormLabel
            font.family: Style.fontFamily
            color: Style.textMetadataColor
            horizontalAlignment: Text.AlignRight
            Layout.fillWidth: true
            Layout.topMargin: Style.spacingSmall
            visible: !confirmDialog.allowAccept
        }

        RowLayout {
            id: confirmButtonRow
            Layout.fillWidth: true
            Layout.topMargin: Style.spacingSmall
            spacing: Style.spacingMedium
            visible: confirmDialog.allowAccept
            Item { Layout.fillWidth: true }

            ImButton {
                id: cancelButton
                objectName: "confirmWriteCancelButton"
                text: CommonStrings.cancel
                accessibleDescription: qsTr("Cancel and return to the write summary without erasing the storage device")
                activeFocusOnTab: true
                onClicked: confirmDialog.close()
            }

            ImButtonRed {
                id: acceptBtn
                objectName: "confirmWriteAcceptButton"
                text: confirmDialog.allowAccept ? qsTr("I understand, erase and write") : qsTr("Please wait...")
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

        // The user cancelled the write: go back to the summary, ready to
        // write again (this is what the Cancel button's description promises).
        // Without this the step stayed on an empty progress view with the
        // Write button disabled.
        function onCancelled() {
            root.imageWriter.resetWriteState()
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
    
    Component.onCompleted: {
        // Configure image source and EVE config whenever this step is shown
        var cfg = root.wizardContainer
        if (cfg.useLocalImage && cfg.eveLocalImagePath.length > 0) {
            root.imageWriter.setSrc("file://" + cfg.eveLocalImagePath)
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
            var items = []
            if (summaryLayout.visible) {
                // Only include text labels when screen reader is active
                if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                    items.push(summaryHeading)
                    items.push(osLabel)
                    items.push(storageLabel)
                    items.push(configLabel)
                }
            }
            return items
        }, 0)
        
        // Register progress section (when writing/complete)
        registerFocusGroup("progress", function() {
            var items = []
            if (progressLayout.visible) {
                // Only include progress text when screen reader is active
                if (ImageWriterSingleton && ImageWriterSingleton.screenReaderActive) {
                    items.push(progressText)
                }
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
