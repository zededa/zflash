/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025 ZEDEDA, Inc.
 *
 * ZFlash — main wizard container.
 * Five sequential steps:
 *   0  EveVersionStep      — choose EVE version / local image
 *   1  StorageSelectionStep — pick target drive
 *   2  EveCustomizationStep — controller URL, network, certs
 *   3  WritingStep          — write + verify progress
 *   4  DoneStep             — completion screen
 */
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

import RpiImager

Item {
    id: root

    required property ImageWriter imageWriter
    property var optionsPopup: null
    property var overlayRootRef: null
    property string networkInfoText: ""

    // ── Step index constants ──────────────────────────────────────────────
    readonly property int stepEveVersion:        0
    readonly property int stepStorageSelection:  1
    readonly property int stepEveCustomization:  2
    readonly property int stepWriting:           3
    readonly property int stepDone:              4
    readonly property int totalSteps:            5

    // Current step — starts at 0, driven by nextStep() / previousStep()
    property int currentStep: 0

    // Browsing the other destination tab keeps the previous choice until
    // it is replaced, but only the visible choice can advance the wizard.
    readonly property StorageSelectionStep destinationStep: wizardStack.currentItem as StorageSelectionStep
    readonly property bool destinationReady: !destinationStep || destinationStep.nextButtonEnabled
    readonly property bool reviewingFile: destinationStep ? destinationStep.fileMode : saveToFile

    // Completion is the result of the fourth step, not another input.
    readonly property var stepNames: [
        qsTr("Image"), qsTr("Destination"), qsTr("Configuration"),
        reviewingFile ? qsTr("Review & save") : qsTr("Review & flash")
    ]
    readonly property var stepDetails: [
        useLocalImage ? eveLocalImagePath.split("/").pop() : eveVersion ? "EVE-OS " + eveVersion.replace(/-lts$/i, "") : "",
        saveFileInfo ? saveFileInfo.name : selectedStorageName,
        eveConfig.bootstrapConfigPath ? qsTr("Bootstrap config") : eveConfig.controllerUrl || eveConfig.wifiSsid || "",
        ""
    ]

    // ── Write state (derived from C++ state machine) ─────────────────────
    readonly property bool isWriting: {
        var s = imageWriter.writeState
        return s === ImageWriter.Preparing || s === ImageWriter.Writing ||
               s === ImageWriter.Verifying || s === ImageWriter.Finalizing ||
               s === ImageWriter.Cancelling
    }

    // ── Step unlock tracking ──────────────────────────────────────────────
    // Bit N is set when step N becomes navigable (user has passed through it).
    property int permissibleStepsBitmap: 1   // step 0 always open

    function markStepPermissible(stepIndex) {
        permissibleStepsBitmap |= (1 << stepIndex)
    }
    function isStepPermissible(stepIndex) {
        if (stepIndex > currentStep && !destinationReady) return false
        return (permissibleStepsBitmap & (1 << stepIndex)) !== 0
    }
    function invalidateStepsFrom(fromStepIndex) {
        var mask = (1 << fromStepIndex) - 1
        permissibleStepsBitmap &= mask
    }

    // ── Selections (displayed in WritingStep summary) ─────────────────────
    property string selectedOsName: ""        // e.g. "EVE OS 12.5.0 amd64/kvm/generic"
    property string selectedStorageName: ""
    property string selectedDeviceId: ""
    property bool selectedSystemDrive: false
    property string committedImage: ""
    property string destinationNotice: ""
    property bool editInstallation: false
    readonly property string targetDisks: eveIsIsoImage ? "" : (eveConfig.nukeDisks || "").trim()
    readonly property bool hasDestination: saveToFile || selectedDeviceId.length > 0
    property string selectedStorageDetail: ""
    // Set when the image is saved to a file instead of written to a drive
    property string saveFilePath: ""
    readonly property bool saveToFile: saveFilePath.length > 0
    property var saveFileInfo: null
    onSaveFilePathChanged: refreshSaveFileInfo()

    function refreshSaveFileInfo() {
        saveFileInfo = saveFilePath.length ? imageWriter.saveFileInfo(saveFilePath) : null
    }

    onCurrentStepChanged: {
        if (currentStep === stepStorageSelection || currentStep === stepWriting)
            refreshSaveFileInfo()
    }

    // A release has a raw image, which is what gets written to a drive, and
    // usually also an installer ISO and a network boot archive
    // (installer-net.tar). Those two can be saved as a file instead:
    // saveVariant is "iso" or "nettar" then, the eve* properties below
    // describe that file, and eveRawSelection keeps what they were for the raw
    // image. "" = the raw image.
    property string saveVariant: ""
    property var eveRawSelection: null
    // Save the raw image zstd-compressed (.raw.zst)
    property bool saveCompressed: false
    // The other files of the selected release ("" if it has none); set by the Version step
    property string eveIsoUrl: ""
    property real eveIsoSize: 0
    property string eveNetTarUrl: ""
    property real eveNetTarSize: 0

    function setSaveVariant(kind) {
        if (kind === root.saveVariant)
            return
        // Back to the raw image first
        var raw = root.eveRawSelection
        root.saveVariant = ""
        root.eveRawSelection = null
        if (raw) {
            root.eveDownloadUrl = raw.url
            root.eveDownloadSize = raw.size
            root.eveIsCompressedImage = raw.compressed
            root.eveImageSize = raw.imageSize
            root.eveImageSha256 = raw.sha256
            root.eveIsIsoImage = false
            root.selectedOsName = raw.osName
        }
        if (kind !== "iso" && kind !== "nettar")
            return
        root.eveRawSelection = {
            url: root.eveDownloadUrl, size: root.eveDownloadSize, compressed: root.eveIsCompressedImage,
            imageSize: root.eveImageSize, sha256: root.eveImageSha256, osName: root.selectedOsName
        }
        var url = kind === "iso" ? root.eveIsoUrl : root.eveNetTarUrl
        var size = kind === "iso" ? root.eveIsoSize : root.eveNetTarSize
        root.eveDownloadUrl = url
        root.eveDownloadSize = size
        root.eveIsCompressedImage = false
        root.eveImageSize = size
        root.eveImageSha256 = ""   // the release list has checksums for the raw image only
        // Neither takes the installer options: the Configuration step goes by this
        root.eveIsIsoImage = true
        root.selectedOsName = (kind === "iso" ? qsTr("%1 (installer ISO)") : qsTr("%1 (network boot archive)")).arg(root.selectedOsName)
        root.saveVariant = kind
    }

    // ── Completion snapshot (used by DoneStep — all false for ZFlash) ──
    property var completionSnapshot: ({
        customizationSupported: false,
        hostnameConfigured: false,
        localeConfigured: false,
        userConfigured: false,
        wifiConfigured: false,
        sshEnabled: false,
        piConnectEnabled: false,
        ifI2cEnabled: false,
        ifSpiEnabled: false,
        if1WireEnabled: false,
        ifSerial: "",
        featUsbGadgetEnabled: false
    })

    // ── EVE version / image selection ─────────────────────────────────────
    property string eveVersion: ""            // e.g. "12.5.0"
    property string eveArch: "amd64"          // amd64 | arm64 | riscv64
    property string eveHypervisor: "kvm"      // kvm | xen
    property string evePlatform: "generic"    // generic | nvidia-jp5 | …
    property string eveLocalImagePath: ""     // set when user picks a local .raw file
    property bool   useLocalImage: false
    property string eveDownloadUrl: ""        // resolved by EveVersionStep.syncState()
    property double eveDownloadSize: 0        // download size in bytes (compressed size if eveIsCompressedImage; double avoids int32 overflow)
    property bool   eveIsCompressedImage: false // true = .raw.zst / legacy .img: eveDownloadSize is not the size written to the drive
    property double eveImageSize: 0           // size of the image as written to the drive, in bytes; 0 = not known
    property string eveImageSha256: ""        // SHA-256 of that image from the release list; "" = not checked
    property bool   eveIsIsoImage: false      // true = installer ISO or network boot archive: no installer options, no FR201

    // ── EVE device configuration ──────────────────────────────────────────
    // Keys as EveConfigurator (src/eveconfigurator.h) reads them
    property var eveConfig: ({
        controllerUrl:      "",       // set to the default cluster when a release is chosen
        rootCertPath:       "",       // controller root certificate (private CA)
        onboardCertPath:    "",       // onboarding certificate
        onboardKeyPath:     "",       // onboarding key
        authorizedKeys:     "",       // SSH public key for the debug console
        interfaces:         [],       // [{ ifName, mode, isMgmt, ip, gateway, dns, ntp, vlans: [{ tag, mode, isMgmt, ip, gateway, dns }] }]
        wifiSsid:           "",
        wifiPassword:       "",
        proxyEnabled:       false,
        proxyMethod:        "address", // how the device finds the proxy: address | wpad | pacUrl | pacFile
        proxyAddress:       "",       // host:port
        proxyExceptions:    "",
        proxyPacUrl:        "",
        proxyPacFilePath:   "",
        proxyInspects:      false,    // encrypted traffic is inspected (by a proxy or a firewall)
        proxyCertPaths:     [],       // CA certificates of whatever inspects the traffic
        installDisk:        "",
        persistDisk:        "",
        nukeDisks:          "",
        softSerial:         "",
        console:            "",       // "" (image default) | "vga" | "serial"
        rebootAfterInstall: false,
        hardware:           "",       // "" | "fr201" | "fr201-nvme"
        bootstrapConfigPath: ""       // bootstrap-config.pb from the controller
    })
    // The controller clusters offered in the Configuration step
    readonly property var eveKnownControllers: [
        "zedcloud.zededa.net",
        "zedcloud.gmwtus.zededa.net",
        "zedcloud.pacteu.zededa.net"
    ]
    // "simple" | "advanced": how much the Configuration step shows. Saved.
    property string eveConfigMode: "simple"
    // -1 follows the image source until the user makes a selection.
    // Keep the custom draft when switching to a cluster or changing views.
    property int eveControllerChoice: -1
    property string eveCustomController: ""
    property bool eveConfigured: false

    // What the Configuration step adds to the drive, in one line (Write and Done pages)
    function eveConfigSummary() {
        var c = root.eveConfig
        var parts = []
        // An ISO takes everything except the installer options (see
        // EveConfigurator): leave those out of the summary
        var iso = root.eveIsIsoImage
        if (c.controllerUrl)                parts.push(qsTr("Controller %1").arg(c.controllerUrl))
        // c.hardware (OnLogic FR201) is chosen in the Platform list and shown
        // with the image, not here
        if (c.bootstrapConfigPath) {
            parts.push(qsTr("Bootstrap config"))
        } else {
            var ifaces = c.interfaces || []
            for (var i = 0; i < ifaces.length; i++) {
                var f = ifaces[i]
                if (!f.ifName) continue
                var t = f.ifName + " " + (f.mode === "static" ? (f.ip || qsTr("static")) : qsTr("DHCP"))
                var vl = (f.vlans || []).filter(function(v) { return ("" + v.tag).length > 0 })
                if (vl.length > 0)
                    t += " " + qsTr("+ VLAN %1").arg(vl.map(function(v) { return v.tag }).join(", "))
                parts.push(t)
            }
            if (c.wifiSsid)                 parts.push(qsTr("WiFi %1").arg(c.wifiSsid))
            if (c.proxyEnabled) {
                var m = c.proxyMethod || "address"
                var p = m === "wpad" ? qsTr("Proxy by automatic discovery")
                      : m === "pacUrl" || m === "pacFile" ? qsTr("Proxy by PAC script")
                      : c.proxyAddress && !c.proxyAddress.includes("@") ? qsTr("Proxy %1").arg(c.proxyAddress) : qsTr("Proxy")
                parts.push(p)
            }
            var n = c.proxyInspects ? (c.proxyCertPaths || []).length : 0
            if (n > 0)
                parts.push(n === 1 ? qsTr("Inspection CA certificate") : qsTr("%1 inspection CA certificates").arg(n))
        }
        if (c.rootCertPath)                 parts.push(qsTr("Controller root certificate"))
        if (c.onboardCertPath)              parts.push(qsTr("Onboarding certificate"))
        if (c.authorizedKeys)               parts.push(qsTr("SSH key"))
        if (!iso) {
            if (c.installDisk)              parts.push(qsTr("Install disk %1").arg(c.installDisk))
            if (c.persistDisk)              parts.push(qsTr("/persist disk %1").arg(c.persistDisk))
            if (c.nukeDisks)                parts.push(qsTr("Wipe %1").arg(c.nukeDisks))
            if (c.softSerial)               parts.push(qsTr("Soft serial %1").arg(c.softSerial))
            if (c.console === "serial")     parts.push(qsTr("Serial console"))
            if (c.console === "vga")        parts.push(qsTr("Screen console"))
            if (c.rebootAfterInstall)       parts.push(qsTr("Reboot after install"))
        }
        return parts.length > 0 ? parts.join(" · ") : qsTr("None")
    }

    // The settings that only the Advanced view shows, as short names. The
    // Simple view lists them so that nothing is applied unseen.
    function eveAdvancedSettings() {
        var c = root.eveConfig
        var names = []
        if ((c.interfaces || []).some(function(f) { return f.ifName }) && !c.bootstrapConfigPath)
            names.push(qsTr("network interfaces"))
        // (another way of finding the proxy than its address is shown in the Simple view itself)
        if (c.proxyEnabled && (c.proxyMethod || "address") === "address" && c.proxyExceptions && !c.bootstrapConfigPath)
            names.push(qsTr("proxy exceptions"))
        if (c.proxyInspects && (c.proxyCertPaths || []).length > 1 && !c.bootstrapConfigPath)
            names.push(qsTr("more inspection certificates"))
        if (c.rootCertPath)        names.push(qsTr("controller root certificate"))
        if (c.onboardCertPath)     names.push(qsTr("onboarding certificate"))
        if (c.authorizedKeys)      names.push(qsTr("SSH key"))
        if (!root.eveIsIsoImage) {
            if (c.installDisk)         names.push(qsTr("install disk"))
            if (c.persistDisk)         names.push(qsTr("/persist disk"))
            if (c.nukeDisks)           names.push(qsTr("disks to wipe"))
            if (c.softSerial)          names.push(qsTr("soft serial"))
            if (c.console)             names.push(qsTr("console"))
            if (c.rebootAfterInstall)  names.push(qsTr("reboot after install"))
        }
        if (c.bootstrapConfigPath) names.push(qsTr("bootstrap config"))
        return names
    }

    function setEveConfigMode(mode) {
        root.eveConfigMode = mode
        root.imageWriter.setSetting("configMode", mode)
    }

    // "Write another" mode — skip straight to WritingStep after storage re-selection
    property bool writeAnotherMode: false

    // Ephemeral per-run preference: suppress confirmation dialogs for this session
    property bool disableWarnings: false

    signal wizardCompleted()

    // ── Focus anchor for global Tab key handling ──────────────────────────
    Item {
        id: focusAnchor
        focus: true
        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Tab) {
                var currentStepItem = wizardStack.currentItem
                if (currentStepItem && typeof currentStepItem.getNextFocusableElement === 'function') {
                    if (event.modifiers & Qt.ShiftModifier) {
                        var prev = currentStepItem.getPreviousFocusableElement(null)
                        if (prev) prev.forceActiveFocus()
                    } else {
                        var next = currentStepItem.getNextFocusableElement(null)
                        if (next) next.forceActiveFocus()
                    }
                    event.accepted = true
                }
            }
        }
    }

    Component.onCompleted: {
        if (imageWriter) {
            var savedTheme = imageWriter.getStringSetting("theme")
            if (Style.themeIndex(savedTheme) >= 0)
                Style.themeMode = savedTheme
            Style.iconMode = Style.iconFor(imageWriter.getStringSetting("appIcon")).key
            // Restore how much the Configuration step shows
            if (imageWriter.getStringSetting("configMode") === "advanced") {
                eveConfigMode = "advanced"
            }
        }
    }

    // ── Navigation ────────────────────────────────────────────────────────
    // A finished write (succeeded, failed or cancelled) stays recorded in the
    // writer until it is told otherwise. Clear it whenever the user moves to
    // any step other than Done, so that the write step always starts from a
    // clean summary instead of showing the previous run's outcome.
    function forgetFinishedWrite(targetStep) {
        if (targetStep !== stepDone) {
            imageWriter.resetWriteState()
        }
    }

    function clearDestination(message = "") {
        setSaveVariant("")
        imageWriter.setDst("")
        selectedDeviceId = ""
        selectedSystemDrive = false
        selectedStorageName = ""
        selectedStorageDetail = ""
        saveFilePath = ""
        saveCompressed = false
        destinationNotice = message
        invalidateStepsFrom(stepEveCustomization)
    }

    function showInstallation() {
        editInstallation = true
        jumpToStep(stepEveCustomization)
    }

    function configIssue() {
        if (eveControllerChoice === eveKnownControllers.length && !eveConfig.controllerUrl.trim())
            return { field: "controller.address", message: qsTr("Enter a controller address or choose a cluster.") }
        return imageWriter.eveConfigIssue(eveConfig)
    }

    function checkDestination() {
        var target = saveToFile ? saveFilePath : selectedDeviceId
        if (hasDestination && imageWriter.destinationMatches(target) &&
            !(saveToFile && useLocalImage && imageWriter.sameImageFile(eveLocalImagePath, target, saveCompressed)))
            return true
        clearDestination(qsTr("Choose a destination again before continuing."))
        if (currentStep !== stepStorageSelection)
            jumpToStep(stepStorageSelection)
        return false
    }

    // Used for every route to Review and again just before the writer starts.
    function checkReview() {
        if (!checkDestination()) return false
        if (currentStep === stepEveCustomization)
            return wizardStack.currentItem.checkConfig()
        if (configIssue().message.length > 0) {
            jumpToStep(stepEveCustomization)
            wizardStack.currentItem.checkConfig()
            return false
        }
        return true
    }

    function navigate(step) {
        if (isWriting || step === currentStep) return
        if (currentStep === stepDone) {
            clearDestination()
            step = Math.min(step, stepStorageSelection)
        }
        if (step > currentStep) {
            if (!destinationReady) return
            if (currentStep === stepEveVersion) {
                var image = wizardStack.currentItem
                if (!image.nextButtonEnabled) return
                image.syncState()
                var key = JSON.stringify([useLocalImage, useLocalImage ? eveLocalImagePath : eveDownloadUrl,
                                          eveConfig.hardware, eveImageSize])
                if (key !== committedImage) {
                    if (committedImage.length) {
                        clearDestination(qsTr("The image changed. Choose where to write it."))
                        step = stepStorageSelection
                    }
                    committedImage = key
                }
            }
            if (step === stepWriting && !checkReview()) return
            if (step === stepEveCustomization && !checkDestination()) return
        }
        jumpToStep(step)
    }

    function nextStep() {
        var step = writeAnotherMode && currentStep === stepStorageSelection ? stepWriting : currentStep + 1
        navigate(step)
    }

    // Completion has a single destination. A late notification must never
    // navigate away from the result or clear the user's selected destination.
    Connections {
        target: root.imageWriter
        function onSuccess() {
            if (root.currentStep === root.stepWriting && root.imageWriter.writeState === ImageWriter.Succeeded)
                root.jumpToStep(root.stepDone)
        }
    }

    function previousStep() {
        navigate(currentStep - 1)
    }

    function jumpToStep(stepIndex) {
        if (stepIndex < 0 || stepIndex >= totalSteps) return
        if (stepIndex === stepEveVersion || stepIndex >= stepEveCustomization)
            writeAnotherMode = false
        if (stepIndex <= stepStorageSelection && selectedSystemDrive)
            clearDestination(qsTr("System drives are hidden. Choose a destination again."))
        markStepPermissible(stepIndex)
        forgetFinishedWrite(stepIndex)
        currentStep = stepIndex
        wizardStack.clear()
        wizardStack.push(getStepComponent(stepIndex))
    }

    function resetToWriteStep() {
        clearDestination()
        writeAnotherMode = true
        jumpToStep(stepStorageSelection)
    }

    // ── Step component lookup ─────────────────────────────────────────────
    function getStepComponent(stepIndex) {
        switch (stepIndex) {
            case stepEveVersion:        return eveVersionStep
            case stepStorageSelection:  return storageSelectionStep
            case stepEveCustomization:  return eveCustomizationStep
            case stepWriting:           return writingStep
            case stepDone:              return doneStep
            default:                    return null
        }
    }

    // ── Main layout ───────────────────────────────────────────────────────
    RowLayout {
        anchors.fill: parent
        spacing: 0

        WizardSidebar {
            id: sidebar
            wizard: root
            onSettingsRequested: {
                if (!root.optionsPopup) return
                if (!root.optionsPopup.wizardContainer)
                    root.optionsPopup.wizardContainer = root
                root.optionsPopup.open()
            }
        }

        // ── Main content / wizard stack ───────────────────────────────────
        StackView {
            id: wizardStack
            Layout.fillWidth: true
            Layout.fillHeight: true

            initialItem: eveVersionStep

            pushEnter: Transition {
                PropertyAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
            }
            pushExit: Transition {
                PropertyAnimation { property: "opacity"; from: 1; to: 0; duration: 200 }
            }
            popEnter: Transition {
                PropertyAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
            }
            popExit: Transition {
                PropertyAnimation { property: "opacity"; from: 1; to: 0; duration: 200 }
            }

            onCurrentItemChanged: {
                if (currentItem) {
                    Qt.callLater(function() {
                        if (currentItem && currentItem.initialFocusItem) {
                            currentItem.initialFocusItem.forceActiveFocus()
                        } else if (currentItem && currentItem._focusableItems && currentItem._focusableItems.length > 0) {
                            currentItem._focusableItems[0].forceActiveFocus()
                        }
                    })
                }
            }
        }
    } // RowLayout

    // ── Step components ───────────────────────────────────────────────────

    Component {
        id: eveVersionStep
        EveVersionStep {
            id: eveVersionStepItem
            imageWriter: root.imageWriter
            wizardContainer: root
            showBackButton: false
            sidebarButtons: sidebar.navigationButtons
            onNextClicked: root.nextStep()
        }
    }

    Component {
        id: storageSelectionStep
        StorageSelectionStep {
            imageWriter: root.imageWriter
            wizardContainer: root
            sidebarButtons: sidebar.navigationButtons
            onNextClicked: root.nextStep()
            onBackClicked: root.previousStep()
        }
    }

    Component {
        id: eveCustomizationStep
        EveCustomizationStep {
            imageWriter: root.imageWriter
            wizardContainer: root
            sidebarButtons: sidebar.navigationButtons
            // Only go on when the settings can be written as they are
            onNextClicked: root.nextStep()
            onBackClicked: root.previousStep()
        }
    }

    Component {
        id: writingStep
        WritingStep {
            imageWriter: root.imageWriter
            wizardContainer: root
            sidebarButtons: sidebar.navigationButtons
            onBackClicked: root.previousStep()
        }
    }

    Component {
        id: doneStep
        DoneStep {
            imageWriter: root.imageWriter
            wizardContainer: root
            showBackButton: false
            nextButtonText: CommonStrings.finish
            sidebarButtons: sidebar.navigationButtons
            onNextClicked: root.wizardCompleted()
        }
    }
}
