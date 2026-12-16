/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 ZEDEDA, Inc.
 *
 * Step 0 — EVE OS version / image selection.
 *
 * Releases come from the EVE-OS release list (eve-os.json) via
 * EveReleaseFetcher, shown as cascading combos.
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic as Basic
import QtQuick.Layouts
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root

    required property ImageWriter imageWriter
    required property var wizardContainer

    title: qsTr("Choose an image")

    showBackButton: false
    nextButtonText: qsTr("Choose destination")
    showForwardArrow: true
    showNextButton: true
    nextButtonEnabled: {
        if (tabBar.currentIndex === 0) {
            return versionCombo.currentIndex >= 0
                   && root.selectedArch.length > 0
                   && hvCombo.currentIndex >= 0
                   && platformCombo.currentIndex >= 0
                   && !noAssetWarning.visible
                   && !releaseFetcher.loading
                   // Wait for the image size lookup (one small request), so the
                   // next steps can check that the drive is large enough.
                   && !releaseFetcher.probingImageSize
        } else {
            return localPathField.text.length > 0
        }
    }

    // ── EveReleaseFetcher instance ─────────────────────────────────────────
    EveReleaseFetcher {
        id: releaseFetcher

        // The real (decompressed) size of the selected compressed image has
        // been read from the file's header.
        onImageSizeKnown: function(url, size) {
            if (url === root.wizardContainer.eveDownloadUrl) {
                root.wizardContainer.eveImageSize = size
            }
        }

        onReleasesReady: {
            root.fetchError = ""
            // Restore prior version selection after a fetch (initial load only).
            var savedVersion = root.wizardContainer.eveVersion
            if (savedVersion.length > 0) {
                var idx = releaseFetcher.versions.indexOf(savedVersion)
                if (idx >= 0) {
                    versionCombo.currentIndex = idx
                    root._refreshArchModel()
                    return
                }
            }
            if (releaseFetcher.versions.length > 0 && versionCombo.currentIndex < 0) {
                versionCombo.currentIndex = 0
            }
            root._refreshArchModel()
        }

        onFetchFailed: function(msg) {
            root.fetchError = qsTr("Could not load releases: %1").arg(msg)
        }
    }

    // Message shown when the release list could not be loaded
    property string fetchError: ""

    // ── Cascading model arrays ─────────────────────────────────────────────
    property var archModel: []
    property string selectedArch: ""
    property var hvModel: []
    property var platformModel: []       // what the Device model list shows
    // One entry per line of platformModel: { label, platform, hardware }.
    // Most lines are a platform of the release. The OnLogic FR201 lines are
    // the generic arm64 image plus a change to its boot files, which is made
    // after writing (hardware: "fr201" | "fr201-nvme").
    property var platformChoices: []

    function _choice() {
        var i = platformCombo.currentIndex
        return (i >= 0 && i < root.platformChoices.length) ? root.platformChoices[i] : null
    }

    // The FR201 boot files are in EVE-OS 14.5 and later
    function _hasFr201Files(version) {
        var m = /^(\d+)\.(\d+)/.exec(version)
        if (!m) return false
        var major = parseInt(m[1]), minor = parseInt(m[2])
        return major > 14 || (major === 14 && minor >= 5)
    }

    function _setHardware(hw) {
        if (root.wizardContainer.eveConfig.hardware === hw) return
        var c = Object.assign({}, root.wizardContainer.eveConfig)
        c.hardware = hw
        root.wizardContainer.eveConfig = c
    }

    function _refreshArchModel() {
        var v = versionCombo.currentIndex >= 0 ? releaseFetcher.versions[versionCombo.currentIndex] : ""
        root.archModel = v.length > 0 ? releaseFetcher.archesForVersion(v) : []
        // Preserve prior selection if still available
        var savedArch = root.wizardContainer.eveArch
        root.selectedArch = root.archModel.includes(savedArch) ? savedArch : (root.archModel[0] || "")
        root._refreshHvModel()
    }

    function _refreshHvModel() {
        var v = versionCombo.currentIndex >= 0 ? releaseFetcher.versions[versionCombo.currentIndex] : ""
        var a = root.selectedArch
        root.hvModel = (v.length > 0 && a.length > 0) ? releaseFetcher.hypervisorsFor(v, a) : []
        var savedHv = root.wizardContainer.eveHypervisor
        var idx = root.hvModel.indexOf(savedHv)
        hvCombo.currentIndex = (idx >= 0) ? idx : (root.hvModel.length > 0 ? 0 : -1)
        root._refreshPlatformModel()
    }

    function _refreshPlatformModel() {
        var v = versionCombo.currentIndex >= 0 ? releaseFetcher.versions[versionCombo.currentIndex] : ""
        var a = root.selectedArch
        var h = hvCombo.currentIndex >= 0 ? root.hvModel[hvCombo.currentIndex] : ""
        // Read the earlier choice first: filling the list below can already
        // move the selection, which writes it back
        var savedPlatform = root.wizardContainer.evePlatform
        var savedHardware = root.wizardContainer.eveConfig.hardware || ""
        var platforms = (v.length > 0 && a.length > 0 && h.length > 0)
                        ? releaseFetcher.platformsFor(v, a, h) : []
        var choices = []
        for (var i = 0; i < platforms.length; i++) {
            choices.push({ label: platforms[i], platform: platforms[i], hardware: "" })
            // EVE-OS supports the FR201 with KVM only. The boot files are
            // changed after writing, which only works for RAW images.
            if (platforms[i] === "generic" && a === "arm64" && h === "kvm" && root._hasFr201Files(v)
                    && !releaseFetcher.isIsoAsset(v, a, h, "generic")) {
                choices.push({ label: qsTr("OnLogic FR201"), platform: "generic", hardware: "fr201" })
                choices.push({ label: qsTr("OnLogic FR201 without eMMC"), platform: "generic", hardware: "fr201-nvme" })
            }
        }
        root.platformChoices = choices
        root.platformModel = choices.map(function(c) { return c.label })
        var idx = -1
        for (var j = 0; j < choices.length && idx < 0; j++)
            if (choices[j].platform === savedPlatform && choices[j].hardware === savedHardware)
                idx = j
        if (idx < 0)
            idx = platforms.indexOf(savedPlatform) >= 0
                  ? choices.map(function(c) { return c.label }).indexOf(savedPlatform) : -1
        platformCombo.currentIndex = (idx >= 0) ? idx : (choices.length > 0 ? 0 : -1)
        // Keep the wizard state up to date so the Writing step sees fresh values
        root._scheduleSync()
    }

    // The selection is written to the wizard once the lists have settled, not
    // at every step in between. While a list is being filled (the step is
    // opened again, or the releases are reloaded) the boxes pass through
    // "first entry" states; written back at once, those replaced the earlier
    // choice before it could be restored, so going back to this step lost the
    // version, architecture and platform that had been chosen.
    function _scheduleSync() {
        Qt.callLater(root._syncWizardDownloadState)
        Qt.callLater(root.rebuildFocusOrder)
    }

    function _syncWizardDownloadState() {
        if (root.wizardContainer.currentStep !== root.wizardContainer.stepEveVersion || tabBar.currentIndex !== 0)
            return
        var v = versionCombo.currentIndex >= 0 ? releaseFetcher.versions[versionCombo.currentIndex] : ""
        var a = root.selectedArch
        var h = hvCombo.currentIndex >= 0 ? root.hvModel[hvCombo.currentIndex] : ""
        // The lists describe the release's preferred image. If its ISO had
        // been chosen for saving, that choice ends here: pick the destination again.
        if (root.wizardContainer.saveVariant.length > 0)
            root.wizardContainer.clearDestination()
        var choice = root._choice()
        var p = choice ? choice.platform : ""
        root._setHardware(choice ? choice.hardware : "")
        root.wizardContainer.eveVersion      = v
        root.wizardContainer.eveArch         = a
        root.wizardContainer.eveHypervisor   = h
        root.wizardContainer.evePlatform     = p
        var hasAll = v.length > 0 && a.length > 0 && h.length > 0 && p.length > 0
        root.wizardContainer.eveDownloadUrl  = hasAll ? releaseFetcher.downloadUrl(v, a, h, p) : ""
        root.wizardContainer.eveDownloadSize = hasAll ? releaseFetcher.downloadSize(v, a, h, p) : 0
        root.wizardContainer.eveIsCompressedImage = hasAll ? releaseFetcher.isCompressedAsset(v, a, h, p) : false
        root.wizardContainer.eveIsIsoImage   = hasAll ? releaseFetcher.isIsoAsset(v, a, h, p) : false
        // The release's installer ISO, offered for saving next to the raw image
        var hasOtherIso = hasAll && !root.wizardContainer.eveIsIsoImage
        root.wizardContainer.eveIsoUrl       = hasOtherIso ? releaseFetcher.isoDownloadUrl(v, a, h, p) : ""
        root.wizardContainer.eveIsoSize      = hasOtherIso ? releaseFetcher.isoDownloadSize(v, a, h, p) : 0
        root.wizardContainer.eveNetTarUrl    = hasAll ? releaseFetcher.netTarDownloadUrl(v, a, h, p) : ""
        root.wizardContainer.eveNetTarSize   = hasAll ? releaseFetcher.netTarDownloadSize(v, a, h, p) : 0
        root.wizardContainer.eveImageSha256  = hasAll ? releaseFetcher.imageSha256(v, a, h, p) : ""
        // Size the image takes on the drive. For uncompressed assets that is
        // the download size. For compressed ones the release list normally
        // gives it; if not, it is read from the file itself: use the value if
        // we already have it and (re)start the lookup otherwise -
        // onImageSizeKnown fills it in when it arrives.
        if (!hasAll) {
            root.wizardContainer.eveImageSize = 0
        } else if (root.wizardContainer.eveIsCompressedImage) {
            root.wizardContainer.eveImageSize = releaseFetcher.imageSize(root.wizardContainer.eveDownloadUrl)
            releaseFetcher.probeImageSize(root.wizardContainer.eveDownloadUrl)
        } else {
            root.wizardContainer.eveImageSize = root.wizardContainer.eveDownloadSize
        }
        root.wizardContainer.selectedOsName  = !hasAll ? ""
            : choice.hardware.length > 0
              ? qsTr("EVE-OS %1 · %2/%3/%4 for %5").arg(v).arg(a).arg(h).arg(p).arg(choice.label)
              : qsTr("EVE-OS %1 · %2/%3/%4").arg(v).arg(a).arg(h).arg(p)
    }

    function sizeLabel(bytes) {
        if (bytes <= 0) return "—"
        const mib = bytes / (1024 * 1024)
        if (mib < 1024) return qsTr("%1 MiB").arg(Math.ceil(mib))
        return qsTr("%1 GiB").arg(Math.ceil(mib / 1024 * 10) / 10)
    }

    component SizeRow: RowLayout {
        required property string iconName
        required property string label
        required property string value
        Layout.fillWidth: true
        spacing: Style.spacingTiny
        ImIcon { name: parent.iconName; size: Style.scaled(17); color: Style.muted }
        Text {
            Layout.fillWidth: true
            text: parent.label
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(13)
            color: Style.muted
            wrapMode: Text.WordWrap
        }
        Text {
            text: parent.value
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(14)
            font.weight: Style.fontWeightSemiBold
            color: Style.text
        }
    }

    component SourceTab: TabButton {
        id: source
        implicitHeight: Style.scaled(31)
        implicitWidth: Math.max(Style.scaled(116), implicitContentWidth + Style.spacingExtraLarge)
        padding: 0
        topInset: 0
        bottomInset: 0
        hoverEnabled: true
        Accessible.role: Accessible.PageTab
        Accessible.name: text
        contentItem: Text {
            text: source.text
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(13)
            font.weight: Style.fontWeightMedium
            color: source.checked || source.hovered ? Style.text : Style.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: Style.spacingTiny
            color: source.checked ? Style.segmentSelected
                 : source.hovered ? Style.tint(Style.segmentTrack, Style.text, 0.07) : "transparent"
            border.width: source.visualFocus ? Style.focusOutlineWidth : source.checked ? 1 : 0
            border.color: source.visualFocus ? Style.focusOutlineColor : Style.tint(color, Style.text, 0.06)
        }
    }

    headerAccessory: [
        Basic.TabBar {
            id: tabBar
            padding: Style.scaled(3)
            spacing: Style.spacingXXSmall
            implicitWidth: 2 * Math.max(releaseTab.implicitWidth, localTab.implicitWidth) + spacing + 2 * padding
            implicitHeight: releaseTab.implicitHeight + 2 * padding
            background: Rectangle {
                radius: Style.controlBorderRadius
                color: Style.segmentTrack
            }
            onCurrentIndexChanged: {
                tabPages.contentY = 0
                if (currentIndex === 0) root._scheduleSync()
                else Qt.callLater(root.rebuildFocusOrder)
            }
            SourceTab { id: releaseTab; text: qsTr("Releases") }
            SourceTab { id: localTab; text: qsTr("Local file") }
        }
    ]

    content: [
        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Tab pages
            Flickable {
                id: tabPages
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                contentWidth: width
                contentHeight: tabBar.currentIndex === 0 ? releases.implicitHeight : local.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ImScrollBar { policy: ScrollBar.AsNeeded }
                readonly property real pageWidth: width - (contentHeight > height ? Style.scrollBarWidth + Style.spacingTiny : 0)
                readonly property bool shortPage: height < Style.scaled(490)
                readonly property bool tight: height < Style.scaled(400)

                // Keep keyboard navigation visible when the page needs to scroll.
                Connections {
                    target: root.Window.window
                    function onActiveFocusItemChanged() {
                        const item = target.activeFocusItem
                        let parentItem = item
                        while (parentItem && parentItem !== tabPages.contentItem)
                            parentItem = parentItem.parent
                        if (!parentItem) return
                        const y = item.mapToItem(tabPages.contentItem, 0, 0).y
                        if (y < tabPages.contentY)
                            tabPages.contentY = y
                        else if (y + item.height > tabPages.contentY + tabPages.height)
                            tabPages.contentY = y + item.height - tabPages.height
                    }
                }

                // ── Download pane ─────────────────────────────────────────
                ColumnLayout {
                    id: releases
                    visible: tabBar.currentIndex === 0
                    width: tabPages.pageWidth
                    readonly property bool compact: root.compact || tabPages.shortPage
                    spacing: tabPages.tight ? Style.spacingXSmall : compact ? Style.spacingTiny : Style.spacingSmallPlus

                    Item { implicitHeight: tabPages.tight ? 0 : Style.spacingXSmall }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: releaseFetcher.loading || root.fetchError.length > 0
                        ImBanner {
                            Layout.fillWidth: true
                            kind: releaseFetcher.loading ? "info" : "warn"
                            busy: releaseFetcher.loading
                            text: releaseFetcher.loading ? releaseFetcher.statusMessage : root.fetchError
                        }
                        ImButton {
                            text: qsTr("Retry")
                            visible: !releaseFetcher.loading
                            onClicked: {
                                root.fetchError = ""
                                releaseFetcher.fetchReleases()
                            }
                        }
                    }

                    Rectangle {
                        id: releasePanel
                        Layout.fillWidth: true
                        implicitHeight: releaseContent.implicitHeight + verticalInset + (options.visible ? optionsInset : verticalInset)
                        color: Style.surface
                        border.color: Style.border
                        radius: Style.sectionBorderRadius
                        readonly property int inset: width >= Style.scaled(806) ? Style.spacingExtraLarge : Style.spacingLarge
                        // Spend spare height on both rows, reserving room for wrapping
                        // when the processor moves below the release and size details.
                        readonly property int extraSpacing: Math.max(0, Math.min(Style.spacingTiny,
                            (tabPages.height - Style.scaled(details.inlinePicker ? 340 : 400)) / 15))
                        readonly property int verticalInset: (tabPages.tight ? Style.spacingSmallPlus : Style.scaled(18)) + 3 * extraSpacing
                        readonly property int optionsInset: Style.spacingSmallPlus + 2 * extraSpacing
                        readonly property color rule: Style.tint(Style.surface, Style.text, 0.09)

                        ColumnLayout {
                            id: releaseContent
                            anchors.top: parent.top
                            anchors.topMargin: releasePanel.verticalInset
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: parent.width - 2 * releasePanel.inset
                            spacing: 0

                            // Move the processor below the release and sizes as the sidebar takes space.
                            GridLayout {
                                id: details
                                Layout.fillWidth: true
                                readonly property bool inlinePicker: processorPicker.visible && releasePanel.width >= Style.scaled(697)
                                readonly property real versionWidth: Math.round(releasePanel.width * (inlinePicker ? 0.23 : 0.38)) - 2 * releasePanel.inset
                                columns: inlinePicker ? 5 : 3
                                columnSpacing: releasePanel.inset
                                rowSpacing: Style.spacingMedium

                                ColumnLayout {
                                    Layout.row: 0
                                    Layout.column: 0
                                    Layout.preferredWidth: details.versionWidth
                                    Layout.maximumWidth: details.versionWidth
                                    spacing: details.inlinePicker ? Style.spacingTiny + releasePanel.extraSpacing : Style.scaled(4)
                                    RowLayout {
                                        spacing: Style.spacingTiny
                                        Text {
                                            text: "EVE-OS"
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.scaled(13)
                                            font.weight: Style.fontWeightSemiBold
                                            font.letterSpacing: 1.3
                                            color: Style.text
                                        }
                                        ImPill {
                                            kind: "ok"
                                            radius: 5
                                            border.width: 0
                                            text: qsTr("LTS")
                                            visible: versionCombo.currentText.indexOf("-lts") >= 0
                                        }
                                    }
                                    ImComboBox {
                                        id: versionCombo
                                        minimumPopupWidth: Style.scaled(196)
                                        model: releaseFetcher.versions
                                        enabled: !releaseFetcher.loading && count > 0
                                        leftPadding: 0
                                        rightPadding: Style.scaled(26)
                                        Layout.preferredWidth: Math.min(versionText.implicitWidth + rightPadding, details.versionWidth)
                                        implicitHeight: Style.scaled(details.inlinePicker ? 40 : 36)
                                        displayText: currentIndex >= 0 ? currentText.replace(/-lts$/i, "")
                                                     : releaseFetcher.loading ? qsTr("Loading…") : qsTr("Select version")
                                        Accessible.name: qsTr("EVE-OS version")
                                        onCurrentIndexChanged: root._refreshArchModel()
                                        background: Rectangle {
                                            color: "transparent"
                                            radius: Style.controlBorderRadius
                                            border.width: versionCombo.visualFocus ? Style.focusOutlineWidth : 0
                                            border.color: Style.focusOutlineColor
                                        }
                                        contentItem: Text {
                                            id: versionText
                                            text: versionCombo.displayText
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.scaled(versionCombo.currentIndex < 0 ? 16 : details.inlinePicker ? 32 : 28)
                                            font.bold: true
                                            font.letterSpacing: -1
                                            verticalAlignment: Text.AlignVCenter
                                            fontSizeMode: Text.HorizontalFit
                                            minimumPixelSize: Style.scaled(15)
                                            elide: Text.ElideRight
                                            color: Style.text
                                        }
                                        indicator: ImIcon {
                                            x: versionCombo.width - width
                                            y: (versionCombo.height - height) / 2
                                            name: "chevron-down"
                                            rotation: versionCombo.popup.visible ? 180 : 0
                                            size: Style.scaled(21)
                                            color: Style.accentText
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.row: 0
                                    Layout.column: 1
                                    implicitWidth: 1
                                    Layout.fillHeight: true
                                    color: releasePanel.rule
                                }
                                TargetProcessorPicker {
                                    id: processorPicker
                                    rowSpacing: Style.spacingSmall + releasePanel.extraSpacing
                                    Layout.fillWidth: true
                                    Layout.row: details.inlinePicker ? 0 : 2
                                    Layout.column: details.inlinePicker ? 2 : 0
                                    Layout.columnSpan: details.inlinePicker ? 1 : 3
                                    imageWriter: root.imageWriter
                                    architectures: root.archModel
                                    selection: root.selectedArch
                                    inlineHeading: !details.inlinePicker && releasePanel.width >= Style.scaled(466)
                                    enabled: !releaseFetcher.loading
                                    onSelected: function(architecture) {
                                        if (architecture === root.selectedArch) return
                                        root.selectedArch = architecture
                                        root._refreshHvModel()
                                    }
                                }

                                Rectangle {
                                    visible: processorPicker.visible
                                    Layout.row: details.inlinePicker ? 0 : 1
                                    Layout.column: details.inlinePicker ? 3 : 0
                                    Layout.columnSpan: details.inlinePicker ? 1 : 3
                                    Layout.fillWidth: !details.inlinePicker
                                    Layout.fillHeight: details.inlinePicker
                                    implicitWidth: 1
                                    implicitHeight: 1
                                    color: releasePanel.rule
                                }
                                ColumnLayout {
                                    id: sizes
                                    Layout.row: 0
                                    Layout.column: details.inlinePicker ? 4 : 2
                                    Layout.fillWidth: !details.inlinePicker
                                    Layout.preferredWidth: Math.round(releasePanel.width * 0.38) - 2 * releasePanel.inset
                                    spacing: Style.spacingMedium + releasePanel.extraSpacing
                                    SizeRow {
                                        iconName: "download"
                                        label: qsTr("Download size")
                                        value: root.sizeLabel(root.wizardContainer.eveDownloadSize)
                                    }
                                    SizeRow {
                                        iconName: "drive"
                                        label: qsTr("Minimum drive size")
                                        value: releaseFetcher.probingImageSize ? qsTr("Checking…")
                                             : root.sizeLabel(root.wizardContainer.eveImageSize)
                                    }
                                }
                            }

                            Rectangle {
                                visible: options.visible
                                Layout.fillWidth: true
                                Layout.topMargin: releasePanel.verticalInset
                                Layout.bottomMargin: releasePanel.optionsInset
                                implicitHeight: 1
                                color: releasePanel.rule
                            }

                            GridLayout {
                                id: options
                                Layout.fillWidth: true
                                visible: hvCombo.count > 1 || platformCombo.count > 1 || assetPreview.hasAsset
                                readonly property bool stacked: releasePanel.width < Style.scaled(584)
                                // Reserve the full filename before placing it alongside the menus.
                                readonly property real menuWidth: (hypervisorField.visible ? hypervisorField.implicitWidth + columnSpacing : 0)
                                                               + (modelField.visible ? modelField.implicitWidth + columnSpacing : 0)
                                readonly property bool shareLine: !stacked && menuWidth > 0
                                                                 && menuWidth + assetPreview.fileWidth <= releaseContent.width
                                columns: stacked ? 1 : shareLine ? 3 : 2
                                columnSpacing: Style.spacingLarge
                                rowSpacing: Style.spacingSmall

                                component OptionMenu: ImComboBox {
                                    implicitWidth: implicitContentWidth + leftPadding + rightPadding
                                    implicitHeight: Style.scaled(34) + releasePanel.extraSpacing
                                    leftPadding: Style.spacingSmall
                                    hoverEnabled: true
                                    fieldColor: hovered || popup.visible ? Style.tint(Style.surface, Style.text, 0.07)
                                                : Style.dark ? Style.tint(Style.surface, "black", 0.12) : Style.surface2
                                    font.pixelSize: Style.scaled(14)
                                    font.weight: Style.fontWeightMedium
                                    enabled: !releaseFetcher.loading && count > 0
                                    Layout.preferredWidth: options.stacked ? releaseContent.width * 0.56 : implicitWidth
                                }

                                component OptionLabel: Text {
                                    font.family: Style.fontFamily
                                    font.pixelSize: Style.scaled(13)
                                    color: Style.muted
                                    Layout.fillWidth: options.stacked
                                }

                                RowLayout {
                                    id: hypervisorField
                                    visible: hvCombo.count > 1
                                    Layout.fillWidth: options.stacked
                                    spacing: Style.spacingSmallPlus
                                    OptionLabel { text: hvCombo.Accessible.name }
                                    OptionMenu {
                                        id: hvCombo
                                        minimumPopupWidth: Style.scaled(137)
                                        model: root.hvModel.map(h => h.toUpperCase())
                                        Accessible.name: qsTr("Hypervisor")
                                        onCurrentIndexChanged: root._refreshPlatformModel()
                                    }
                                }
                                RowLayout {
                                    id: modelField
                                    visible: platformCombo.count > 1
                                    Layout.fillWidth: options.stacked
                                    spacing: Style.spacingSmallPlus
                                    OptionLabel { text: platformCombo.Accessible.name }
                                    OptionMenu {
                                        id: platformCombo
                                        minimumPopupWidth: Style.scaled(286)
                                        model: root.platformModel.map(p => p === "generic" ? qsTr("Generic hardware") : p)
                                        Accessible.name: qsTr("Device model")
                                        onCurrentIndexChanged: root._scheduleSync()
                                    }
                                }

                                RowLayout {
                                    id: assetPreview
                                    Layout.fillWidth: true
                                    // Measure independently of the spacer, whose visibility depends on the result.
                                    readonly property real fileWidth: fileIcon.implicitWidth + fileNameLabel.implicitWidth + 2 * spacing
                                    Layout.columnSpan: options.shareLine ? 1 : options.columns
                                    Layout.minimumHeight: Style.scaled(20)
                                    spacing: Style.spacingTiny
                                    visible: hasAsset
                                    readonly property bool hasAsset: !releaseFetcher.loading
                                             && versionCombo.currentIndex >= 0
                                             && root.selectedArch.length > 0
                                             && hvCombo.currentIndex >= 0
                                             && platformCombo.currentIndex >= 0
                                             && root.platformModel.length > 0

                                    readonly property string v: visible ? (releaseFetcher.versions[versionCombo.currentIndex] || "") : ""
                                    readonly property string a: root.selectedArch
                                    readonly property string h: visible ? (root.hvModel[hvCombo.currentIndex] || "") : ""
                                    readonly property var choice: visible ? root._choice() : null
                                    readonly property string p: choice ? choice.platform : ""

                                    Item { Layout.fillWidth: true; visible: options.shareLine }
                                    ImIcon { id: fileIcon; name: "file"; color: Style.muted; size: Style.scaled(15) }
                                    Text {
                                        id: fileNameLabel
                                        Layout.fillWidth: !options.shareLine
                                        text: {
                                            if (!assetPreview.visible) return ""
                                            var fileName = releaseFetcher.assetFileName(assetPreview.v, assetPreview.a, assetPreview.h, assetPreview.p)
                                            if (fileName.length === 0) {
                                                var ext = releaseFetcher.isIsoAsset(assetPreview.v, assetPreview.a, assetPreview.h, assetPreview.p)
                                                          ? "installer.iso" : "installer.raw"
                                                fileName = assetPreview.a + "." + assetPreview.h + "." + assetPreview.p + "." + ext
                                            }
                                            return fileName
                                        }
                                        font.family: Style.fontFamilyMono
                                        font.pixelSize: Style.scaled(12)
                                        color: Style.muted
                                        wrapMode: Text.WrapAnywhere
                                        Accessible.name: qsTr("Will download: %1").arg(text)
                                    }
                                }
                            }
                        }
                    }
                    WizardDescriptionText {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        visible: assetPreview.visible && text.length > 0
                        text: {
                            if (!assetPreview.choice) return ""
                            if (assetPreview.choice.hardware)
                                return qsTr("ZFlash applies the %1 boot settings to the generic image.").arg(assetPreview.choice.label)
                            return root.archModel.length === 1 && platformCombo.count > 1
                                   ? qsTr("Available device models depend on the release and hypervisor.") : ""
                        }
                    }

                    ImBanner {
                        id: noAssetWarning
                        Layout.fillWidth: true
                        kind: "err"
                        text: qsTr("No installer images found for this combination.")
                        visible: !releaseFetcher.loading
                                 && versionCombo.currentIndex >= 0
                                 && root.platformModel.length === 0
                    }

                    // ISO warning — config customization not supported for ISO assets
                    ImBanner {
                        id: isoWarning
                        Layout.fillWidth: true
                        kind: "warn"
                        text: qsTr("This combination is only available as an ISO image. "
                                   + "It will be written to USB as a bootable installer, "
                                   + "but custom configuration (controller URL, network settings) "
                                   + "cannot be applied to ISO images.")
                        visible: assetPreview.visible
                                 && releaseFetcher.isIsoAsset(assetPreview.v, assetPreview.a, assetPreview.h, assetPreview.p)
                    }
                } // Download pane

                // ── Local image pane ──────────────────────────────────────
                ColumnLayout {
                    id: local
                    visible: tabBar.currentIndex === 1
                    width: tabPages.pageWidth
                    spacing: Style.spacingSmallPlus

                    Item { implicitHeight: Style.spacingXSmall }

                    ImCard {
                        Layout.fillWidth: true
                        padding: Style.spacingExtraLarge
                        spacing: Style.spacingMedium
                        ImIcon {
                            Layout.alignment: Qt.AlignHCenter
                            name: "folder"
                            size: Style.scaled(36)
                            color: Style.accentText
                        }
                        Text {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: localPathField.text.length ? localPathField.text.split("/").pop() : qsTr("Choose a local image")
                            textFormat: Text.PlainText
                            font.family: Style.fontFamily
                            font.pixelSize: Style.scaled(21)
                            font.weight: Style.fontWeightSemiBold
                            color: Style.text
                            elide: Text.ElideMiddle
                        }
                        ImTextField {
                            id: localPathField
                            visible: text.length > 0
                            Layout.fillWidth: true
                            readOnly: true
                            text: root.wizardContainer.eveLocalImagePath
                            Accessible.name: qsTr("Image file")
                        }
                        WizardDescriptionText {
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignHCenter
                            text: qsTr("RAW, IMG, RAW.ZST or ISO")
                        }
                        ImButton {
                            id: chooseLocalFile
                            Layout.alignment: Qt.AlignHCenter
                            text: localPathField.text.length ? qsTr("Choose a different file") : qsTr("Choose a file")
                            onClicked: localFilePicker.open()
                        }
                    }
                } // Local image pane
            } // Flickable
        } // ColumnLayout (content root)
    ] // content:

    // File dialog — lives outside content[] so it's not clipped by the content area
    ImFileDialog {
        id: localFilePicker
        parent: Overlay.overlay
        anchors.centerIn: parent
        title: qsTr("Select EVE-OS installer image")
        nameFilters: ["EVE-OS installer images (*.raw *.img *.raw.zst *.iso)", "Raw disk images (*.raw *.img *.raw.zst)", "ISO images (*.iso)", "All files (*)"]
        onAccepted: {
            var path = root.imageWriter.localFilePath(selectedFile)
            root.wizardContainer.eveLocalImagePath = path
            root.wizardContainer.useLocalImage = true
            root.wizardContainer.eveIsIsoImage = path.toLowerCase().endsWith(".iso")
            root.wizardContainer.selectedOsName = qsTr("Local image: %1").arg(path.split("/").pop())
        }
    }

    Component.onCompleted: {
        registerFocusGroup("image", function() {
            return [releaseTab, localTab, versionCombo].concat(processorPicker.focusItems(),
                [hvCombo, platformCombo, localPathField, chooseLocalFile])
        }, 1)
        // Releases loaded earlier are still listed when the step is opened
        // again: show the version that was chosen
        tabBar.currentIndex = root.wizardContainer.useLocalImage ? 1 : 0
        var saved = root.wizardContainer.eveVersion
        var idx = saved.length > 0 ? releaseFetcher.versions.indexOf(saved) : -1
        if (idx >= 0 && versionCombo.currentIndex !== idx)
            versionCombo.currentIndex = idx
        releaseFetcher.fetchReleases()
    }

    // Sync wizard state when Next is clicked — state is already kept live by
    // _syncWizardDownloadState(), so this just sets the tab-dependent flags.
    function syncState() {
        if (tabBar.currentIndex === 0) {
            root.wizardContainer.useLocalImage = false
            root._syncWizardDownloadState()
        } else {
            root.wizardContainer.useLocalImage   = true
            root._setHardware("")   // the hardware choice belongs to the Device model list
            root.wizardContainer.eveDownloadUrl  = ""
            root.wizardContainer.eveDownloadSize = 0
            root.wizardContainer.eveIsCompressedImage = false
            root.wizardContainer.eveImageSize = 0   // local files are sized by the writer itself
            root.wizardContainer.eveIsoUrl = ""
            root.wizardContainer.eveIsoSize = 0
            root.wizardContainer.eveNetTarUrl = ""
            root.wizardContainer.eveNetTarSize = 0
            root.wizardContainer.eveImageSha256 = ""
            root.wizardContainer.eveIsIsoImage = root.wizardContainer.eveLocalImagePath.toLowerCase().endsWith(".iso")
            root.wizardContainer.selectedOsName  = root.wizardContainer.eveLocalImagePath.length > 0
                ? qsTr("Local image: %1").arg(root.wizardContainer.eveLocalImagePath.split("/").pop())
                : ""
        }
    }
}
