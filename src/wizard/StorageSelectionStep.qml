/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2020 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import QtQuick.Layouts
import QtQuick.Window
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root
    
    required property ImageWriter imageWriter
    required property var wizardContainer
    
    title: qsTr("Select storage device")
    subtitle: qsTr("Choose the USB drive to write the installer to, or save it as an image file.")
    showNextButton: true
    // The container holds the choice; this step keeps no copy of it.
    nextButtonEnabled: !!wizardContainer && wizardContainer.selectedStorageName.length > 0
    
    // Leaving with access granted after fullDiskAccessDialog was shown.
    signal accessGranted()

    // False, asking for Full Disk Access, when macOS would refuse the write;
    // asked here so granting it (macOS reopens the app) costs little.
    function deviceAccessAllowed() {
        if (!ImageWriterSingleton.fullDiskAccessDenied())
            return true
        fullDiskAccessDialog.open()
        return false
    }

    // Forward the nextClicked signal as next() function
    // Only auto-advance if no system drive confirmation dialog is needed
    function next() {
        root.nextClicked()
    }
    
    // Conditional next function for keyboard auto-advance
    // Only auto-advance for non-system drives
    function conditionalNext() {
        // Check if current selection is a system drive
        if (dstlist.currentIndex >= 0) {
            var currentItem = dstlist.itemAtIndex(dstlist.currentIndex)
            if (currentItem && currentItem.isSystem) {
                // Don't auto-advance for system drives - let the confirmation dialog handle it
                return
            }
            
            // Fallback: check model directly when itemAtIndex returns null
            // (e.g., when using screen readers on Windows)
            if (!currentItem) {
                var model = ImageWriterSingleton.getDriveList()
                if (model && dstlist.currentIndex < model.rowCount()) {
                    var modelIndex = model.index(dstlist.currentIndex, 0)
                    if (modelIndex && modelIndex.valid) {
                        var isSystemRole = 0x107
                        var isSystem = model.data(modelIndex, isSystemRole)
                        if (isSystem) {
                            // Don't auto-advance for system drives
                            return
                        }
                    }
                }
            }
        }
        // Safe to auto-advance for non-system drives
        root.nextClicked()
    }
    
    property alias dstlist: dstlist
    readonly property string chosenDevice: nextButtonEnabled ? wizardContainer.selectedStorageDevice : ""
    property bool hasValidStorageOptions: false
    property bool hasAnyDevices: false
    property bool hasOnlyReadOnlyDevices: false
    property string enumerationErrorMessage: ""
    // True while the list shows at least one row (selectable or not)
    property bool hasAnyVisibleRows: false
    
    Component.onCompleted: {
        // Register the ListView for keyboard navigation
        root.registerFocusGroup("storage_list", function(){
            return [dstlist, filterSystemDrives]
        }, 0)
        
        // Set the initial focus item to the ListView
        // Initial focus will automatically go to title, then first control (handled by WizardStepBase)
        
        // Initialize hasValidStorageOptions
        root.updateStorageStatus()
        root.restoreSelection()
    }

    // Back and forward rebuilds this step, while the container still holds
    // the choice and so enables Next. Show which drive that is; by device,
    // because two drives can share a name.
    function restoreSelection() {
        var c = root.wizardContainer
        if (!c || !c.selectedStorageName || !c.selectedStorageDevice || dstlist.currentIndex >= 0)
            return
        var model = dstlist.model
        for (var i = 0; model && i < model.rowCount(); i++) {
            if (model.data(model.index(i, 0), 0x101) === c.selectedStorageDevice) {
                dstlist.currentIndex = i
                return
            }
        }
    }
    
    // Watch for device removal - when selectedStorageName becomes empty, clear the currentIndex
    // This ensures that when a device is re-inserted, it won't appear highlighted but not actually selected
    Connections {
        target: root.wizardContainer
        function onSelectedStorageNameChanged() {
            if (!root.wizardContainer.selectedStorageName || root.wizardContainer.selectedStorageName.length === 0) {
                dstlist.currentIndex = -1
            }
        }
    }
    
    // Watch for drive enumeration errors from the model
    // This handles cases where the OS can't enumerate drives (permissions, driver issues, etc.)
    Connections {
        target: ImageWriterSingleton ? ImageWriterSingleton.getDriveList() : null
        function onEnumerationError(errorMessage) {
            root.enumerationErrorMessage = errorMessage || ""
            if (errorMessage) {
                console.warn("Drive enumeration error:", errorMessage)
            }
        }
    }
    
    // Removed drive list polling calls; backend handles device updates
    
    // Content
    content: [
    ColumnLayout {
        anchors.fill: parent
        spacing: Style.spacingSmallPlus

        // Error banner for drive enumeration failures
        ImBanner {
            id: enumerationErrorBanner
            objectName: "storageEnumerationErrorBanner"
            Layout.fillWidth: true
            visible: root.enumerationErrorMessage.length > 0
            kind: "err"
            text: qsTr("Could not list storage devices: %1").arg(root.enumerationErrorMessage)
            Accessible.role: Accessible.AlertMessage
            Accessible.name: qsTr("Error: Could not list storage devices. %1").arg(root.enumerationErrorMessage)
        }

        // The drive list sits in a card: a header row with the filter, then
        // one row per drive.
        ImCard {
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: 0
            spacing: 0

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Style.cardPadding
                Layout.rightMargin: Style.spacingSmall
                Layout.preferredHeight: Style.scaled(48)
                spacing: Style.spacingSmall

                Text {
                    text: qsTr("Drives")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeCaption
                    font.weight: Style.fontWeightSemiBold
                    font.letterSpacing: 1.1
                    font.capitalization: Font.AllUppercase
                    color: Style.muted
                    Accessible.ignored: true
                }

                Item { Layout.fillWidth: true }

                ImCheckBox {
                    id: filterSystemDrives
                    checked: true
                    text: qsTr("Exclude system drives")
                    Accessible.description: qsTr("When checked, system drives are hidden from the list. Uncheck to show all drives including system drives.")

                    onToggled: {
                        if (!checked) {
                            // If warnings are disabled, bypass the confirmation dialog
                            if (root.wizardContainer && root.wizardContainer.disableWarnings) {
                                // Leave checkbox unchecked and continue showing system drives
                                dstlist.forceActiveFocus()
                            } else {
                                // Ask for stern confirmation before disabling filtering
                                confirmUnfilterPopup.open()
                            }
                        }
                    }

                    // Update storage status whenever checked state changes (from any source)
                    onCheckedChanged: {
                        // Defer the update to allow the model to update first
                        Qt.callLater(root.updateStorageStatus)
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.border
            }

        // Storage device list fills available space
        SelectionListView {
            id: dstlist
            objectName: "storageDeviceList"
            // Backed by drive polling rather than a one-off fetch, so the
            // first card appearing is an event and not a page loading.
            announceFirstPopulation: true
            itemNoun: qsTr("storage device")
            itemNounPlural: qsTr("storage devices")
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 1
            Layout.rightMargin: 1
            Layout.bottomMargin: Style.sectionBorderRadius / 2
            model: root.imageWriter.getDriveList()
            delegate: dstdelegate
            keyboardAutoAdvance: true
            nextFunction: root.conditionalNext
            isItemSelectableFunction: root.isStorageItemSelectable
            accessibleName: {
                // Count only visible and selectable devices
                var selectableCount = 0
                for (var i = 0; i < dstlist.count; i++) {
                    if (root.isStorageItemSelectable(i)) {
                        selectableCount++
                    }
                }
                
                var baseName = qsTr("Storage device list")
                
                // Add item count (only selectable items)
                if (selectableCount === 0) {
                    baseName += ". " + qsTr("No devices")
                } else if (selectableCount === 1) {
                    baseName += ". " + qsTr("1 device")
                } else {
                    baseName += ". " + qsTr("%1 devices").arg(selectableCount)
                }
                
                baseName += ". " + qsTr("Use arrow keys to navigate, Enter or Space to select")
                
                // Include the status message if there are no valid options
                if (!root.hasValidStorageOptions) {
                    var statusMsg = root.getStorageStatusMessage()
                    baseName += ". " + statusMsg
                }
                return baseName
            }
            accessibleDescription: ""
            
            // Disable ListView's built-in highlight since delegate handles its own highlighting
            highlight: Item {}
            highlightFollowsCurrentItem: false
            
            onItemSelected: function(index, item) {
                if (index >= 0 && index < dstlist.count) {
                    // Try to use the delegate item if available
                    if (item && typeof item.selectDrive === "function") {
                        item.selectDrive()
                    } else {
                        // Fallback: get data directly from the model
                        // This handles cases where itemAtIndex() returns null
                        // (e.g., when using screen readers on Windows where
                        // delegates may not be instantiated)
                        root.selectDriveByIndex(index)
                    }
                }
            }
            
            onItemDoubleClicked: function(index, item) {
                // First select the item
                if (index >= 0 && index < count && item && typeof item.selectDrive === "function") {
                    item.selectDrive()
                    
                    // Then advance to next step if possible (same as pressing Return)
                    Qt.callLater(function() {
                        if (root.nextButtonEnabled) {
                            root.nextClicked()
                        }
                    })
                }
            }

            // Update storage status when device list changes
            onCountChanged: {
                root.updateStorageStatus()
                root.restoreSelection()
            }
            
            // Shown when there is nothing to pick from. Also read by screen readers.
            Label {
                id: noDevicesLabel
                textFormat: Text.PlainText
                anchors.fill: parent
                anchors.margins: Style.cardPadding
                visible: !root.hasValidStorageOptions && !root.hasAnyVisibleRows
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                wrapMode: Text.WordWrap
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeFormLabel
                color: Style.muted
                text: {
                    // Check for enumeration error first
                    if (root.enumerationErrorMessage.length > 0) {
                        return qsTr("Could not list storage devices: %1").arg(root.enumerationErrorMessage)
                    } else if (!root.hasAnyDevices) {
                        return qsTr("No storage devices found")
                    } else if (root.hasOnlyReadOnlyDevices) {
                        if (filterSystemDrives.checked) {
                            return qsTr("All visible devices are read-only.\nTry connecting a new device, or uncheck\n'Exclude system drives' above.")
                        } else {
                            return qsTr("All devices are read-only.\nPlease connect a writable storage device.")
                        }
                    } else {
                        return qsTr("All devices are hidden by the filter.\nUncheck 'Exclude system drives' above\nto show system drives.")
                    }
                }
                Accessible.role: Accessible.StatusBar
                Accessible.name: text
                Accessible.ignored: false
                
                // Force accessibility update when text changes
                onTextChanged: {
                    if (visible) {
                        // Briefly toggle focus to force screen reader update
                        Accessible.ignored = true
                        // Through the id, and guarded. A deferred call can
                        // outlive the label: once that happens the id reads as
                        // null, while a bare property name has no scope object
                        // left to resolve against and throws ReferenceError
                        // before anything after it runs -- which is how this
                        // announcement came to never happen at all.
                        Qt.callLater(function() {
                            if (noDevicesLabel)
                                noDevicesLabel.Accessible.ignored = false
                        })
                    }
                }
                
                // Announce when becomes visible
                onVisibleChanged: {
                    if (visible) {
                        // Small delay to ensure the text is set before announcing
                        Qt.callLater(function() {
                            if (noDevicesLabel && noDevicesLabel.visible)
                                noDevicesLabel.forceActiveFocus()
                        })
                    }
                }
            }
        }
        } // ImCard

        // The other destination: an image file
        ImBanner {
            Layout.fillWidth: true
            visible: root.wizardContainer.saveToFile || root.saveFileError.length > 0
            kind: root.saveFileError.length > 0 ? "err" : "info"
            text: root.saveFileError.length > 0
                  ? root.saveFileError
                  : qsTr("The image will be saved as a file, not written to a drive: %1").arg(root.wizardContainer.saveFilePath)
        }

        // What the image needs, so the size limits in the list make sense
        Text {
            Layout.fillWidth: true
            text: root.wizardContainer && root.driveImageSize > 0
                  ? qsTr("The selected image takes %1 on the drive. Everything on the drive you choose will be erased.")
                        .arg(root.imageWriter.formatSize(root.driveImageSize))
                  : qsTr("Everything on the drive you choose will be erased.")
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeDescription
            color: Style.muted
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Style.spacingSmallPlus

            Text {
                Layout.fillWidth: true
                text: qsTr("Or, instead of a drive:")
                horizontalAlignment: Text.AlignRight
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
                color: Style.muted
            }

            ImButton {
                id: saveAsFileButton
                text: root.wizardContainer.saveToFile ? qsTr("Change file…") : qsTr("Save as file…")
                accessibleDescription: qsTr("Save the image, with your configuration, as a file instead of writing it to a drive: to write it later, or for network installation.")
                onClicked: {
                    // One format: straight to the file name. Several: ask which.
                    var formats = root.saveFormats()
                    if (formats.length === 1)
                        root.chooseImageFile(formats[0].id)
                    else
                        saveFormatDialog.open()
                }
            }
        }
    }
    ]

    // ── Saving to an image file instead of a drive ─────────────────────────
    property string saveFileError: ""
    property string pendingFormat: ""

    // The size a drive needs. While another file of the release (its ISO or
    // network boot archive) is chosen for saving, the wizard's image size is
    // that file's; a drive would get the raw image.
    readonly property real driveImageSize: {
        var w = root.wizardContainer
        if (!w) return 0
        return (w.saveVariant.length > 0 && w.eveRawSelection) ? w.eveRawSelection.imageSize : w.eveImageSize
    }

    // The selected image itself is an installer ISO (a local .iso, or a
    // release that has no raw image): it can only be saved as it is
    function sourceIsIso() {
        var w = root.wizardContainer
        return w.eveIsIsoImage && w.saveVariant.length === 0
    }

    // What the image can be saved as: [{ id, ext, title, detail, filter }]
    function saveFormats() {
        var w = root.wizardContainer
        var iso = { id: "iso", ext: ".iso", title: qsTr("Installer ISO (.iso)"),
                    detail: qsTr("For network (PXE) installation, remote management consoles (virtual CD) and virtual machines. Installation options are not included."),
                    filter: qsTr("ISO images (*.iso);;All files (*)") }
        if (root.sourceIsIso())
            return [iso]
        var size = root.driveImageSize > 0 ? root.imageWriter.formatSize(root.driveImageSize) : ""
        var formats = [
            { id: "raw", ext: ".raw", title: qsTr("Raw disk image (.raw)"),
              detail: size.length > 0 ? qsTr("To write to a drive later. The file takes %1.").arg(size)
                                      : qsTr("To write to a drive later."),
              filter: qsTr("Raw disk images (*.raw *.img);;All files (*)") },
            { id: "zst", ext: ".raw.zst", title: qsTr("Compressed raw image (.raw.zst)"),
              detail: qsTr("The same image in a much smaller file. Compressing takes about a minute more."),
              filter: qsTr("Compressed raw images (*.raw.zst *.zst);;All files (*)") }
        ]
        // The release's other files. Not for the OnLogic FR201, whose boot
        // files are changed in the raw image; not for a local image file.
        var otherFiles = !w.useLocalImage && !(w.eveConfig && w.eveConfig.hardware)
        if (otherFiles && w.eveIsoUrl.length > 0)
            formats.push(iso)
        if (otherFiles && w.eveNetTarUrl.length > 0)
            formats.push({ id: "nettar", ext: ".installer-net.tar", title: qsTr("Network boot archive (installer-net.tar)"),
                           detail: qsTr("The installer ISO together with the boot loader files, for network (PXE) installation. Installation options are not included."),
                           filter: qsTr("Network boot archives (*.tar);;All files (*)") })
        return formats
    }

    function saveFormat(id) {
        var formats = root.saveFormats()
        for (var i = 0; i < formats.length; i++)
            if (formats[i].id === id)
                return formats[i]
        return formats[0]
    }

    // A name that says what is in the file
    function suggestedImageFileName(formatId) {
        var w = root.wizardContainer
        var ext = root.saveFormat(formatId).ext
        if (w.useLocalImage) {
            var base = w.eveLocalImagePath.split(/[\\/]/).pop().replace(/\.(raw|iso|img)(\.(zst|gz|xz))?$/i, "")
            return (base.length > 0 ? base : "eve") + "-configured" + ext
        }
        var name = "eve-" + w.eveVersion + "-" + w.eveArch + "-" + w.eveHypervisor + "-" + w.evePlatform
        if (w.eveConfig && w.eveConfig.hardware)
            name += "-" + w.eveConfig.hardware
        return name + ext
    }

    function chooseImageFile(formatId) {
        var format = root.saveFormat(formatId)
        var name = root.suggestedImageFileName(format.id)
        var folder = root.imageWriter.defaultSaveFolder()
        root.pendingFormat = format.id
        if (root.imageWriter.nativeFileDialogAvailable()) {
            var path = root.imageWriter.getNativeSaveFileName(qsTr("Save the image as"), folder + "/" + name, format.filter)
            if (path)
                root.useImageFile(path, format.id)
        } else {
            saveImageDialog.nameFilters = format.filter.split(";;")
            saveImageDialog.suggestedFilename = name
            saveImageDialog.currentFolder = (folder.charAt(0) === "/" ? "file://" : "file:///") + folder
            saveImageDialog.open()
        }
    }

    function useImageFile(path, formatId) {
        var w = root.wizardContainer
        var format = root.saveFormat(formatId)
        // The name says what the file is: a compressed image ends in .zst, a
        // network boot archive in installer-net.tar (boot servers go by that),
        // and a name typed without an extension gets the usual one
        var fileName = path.split(/[\\/]/).pop()
        var add = ""
        if (format.id === "zst" && !/\.zst$/i.test(fileName))
            add = /\.(raw|img)$/i.test(fileName) ? ".zst" : ".raw.zst"
        else if (format.id === "nettar" && !/installer-net\.tar$/i.test(fileName))
            add = /\.tar$/i.test(fileName) ? "" : ".installer-net.tar"
        else if (fileName.indexOf(".") < 0)
            add = format.ext
        path += add
        fileName += add
        if (w.useLocalImage && path === w.eveLocalImagePath) {
            root.saveFileError = qsTr("That is the image file being read. Choose another name or folder.")
            return
        }
        // Which file of the release is saved, and whether it is compressed
        w.setSaveVariant(format.id === "iso" && !root.sourceIsIso() ? "iso" : format.id === "nettar" ? "nettar" : "")
        w.saveCompressed = format.id === "zst"
        root.saveFileError = ""
        root.imageWriter.setDstFile(path, w.saveCompressed)
        root.selectedDeviceName = ""
        dstlist.currentIndex = -1
        w.saveFilePath = path
        w.selectedStorageName = qsTr("File %1").arg(fileName)
        root.nextButtonEnabled = true
    }

    // Which kind of file to save
    BaseDialog {
        id: saveFormatDialog
        imageWriter: root.imageWriter
        parent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : Overlay.overlay
        anchors.centerIn: parent

        property var formats: []

        function escapePressed() {
            saveFormatDialog.close()
        }

        onAboutToShow: formats = root.saveFormats()

        Component.onCompleted: {
            registerFocusGroup("formats", function() {
                var items = []
                for (var i = 0; i < formatRepeater.count; i++)
                    items.push(formatRepeater.itemAt(i))
                return items
            }, 0)
            registerFocusGroup("buttons", function() { return [saveFormatCancel] }, 1)
        }
        onOpened: rebuildFocusOrder()

        Text {
            text: qsTr("Save as a file")
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeHeading
            font.weight: Style.fontWeightSemiBold
            color: Style.text
            Layout.fillWidth: true
            Accessible.role: Accessible.Heading
        }
        Text {
            text: qsTr("Your configuration is included. Choose what you need the file for.")
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeDescription
            color: Style.muted
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Repeater {
            id: formatRepeater
            model: saveFormatDialog.formats

            T.AbstractButton {
                id: formatRow
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: Style.scaled(460)
                padding: Style.spacingSmallPlus
                implicitHeight: formatText.implicitHeight + topPadding + bottomPadding
                activeFocusOnTab: true
                focusPolicy: Qt.TabFocus
                hoverEnabled: true
                onClicked: {
                    saveFormatDialog.close()
                    root.chooseImageFile(formatRow.modelData.id)
                }
                Keys.onReturnPressed: clicked()
                Keys.onEnterPressed: clicked()

                background: Rectangle {
                    radius: Style.controlBorderRadius
                    color: formatRow.hovered || formatRow.activeFocus ? Style.accentSoft : Style.surface
                    border.width: formatRow.activeFocus ? 2 : 1
                    border.color: formatRow.hovered || formatRow.activeFocus ? Style.accent : Style.border
                }
                contentItem: ColumnLayout {
                    id: formatText
                    spacing: Style.spacingXXSmall
                    Text {
                        text: formatRow.modelData.title
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeFormLabel
                        font.weight: Style.fontWeightSemiBold
                        color: Style.text
                        Layout.fillWidth: true
                    }
                    Text {
                        text: formatRow.modelData.detail
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeDescription
                        color: Style.muted
                        wrapMode: Text.WordWrap
                        Layout.fillWidth: true
                    }
                }

                Accessible.role: Accessible.Button
                Accessible.name: formatRow.modelData.title
                Accessible.description: formatRow.modelData.detail
                Accessible.onPressAction: clicked()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Style.spacingSmall
            Item { Layout.fillWidth: true }
            ImButton {
                id: saveFormatCancel
                text: CommonStrings.cancel
                activeFocusOnTab: true
                onClicked: saveFormatDialog.close()
            }
        }
    }

    ImSaveFileDialog {
        id: saveImageDialog
        parent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : Overlay.overlay
        anchors.centerIn: parent
        imageWriter: root.imageWriter
        dialogTitle: qsTr("Save the image as")
        onAccepted: {
            var s = String(selectedFile)
            if (s.indexOf("file://") === 0) {
                s = s.substring(7)
                if (/^\/[A-Za-z]:/.test(s))     // file:///C:/… on Windows
                    s = s.substring(1)
            }
            s = decodeURIComponent(s)
            if (s.length > 0)
                root.useImageFile(s, root.pendingFormat)
        }
    }

    // Storage delegate component
    Component {
        id: dstdelegate
        
        Item {
            id: dstitem
            
            required property int index
            required property string device
            required property string description
            required property string size
            required property bool isUsb
            required property bool isScsi
            required property bool isReadOnly
            required property bool isSystem
            required property var mountpoints
            required property QtObject modelData
            property bool isRpiboot: modelData && typeof modelData.isRpiboot !== "undefined" ? modelData.isRpiboot : false
            property bool isFastbootStorage: modelData && typeof modelData.isFastbootStorage !== "undefined" ? modelData.isFastbootStorage : false
            property string fastbootStorageType: modelData && typeof modelData.fastbootStorageType !== "undefined" ? modelData.fastbootStorageType : ""

            readonly property bool shouldHide: isSystem && filterSystemDrives.checked
            // The drive cannot hold the selected image (only when the image size is known)
            readonly property bool tooSmall: !isRpiboot && !isFastbootStorage && root.isTooSmallForImage(size)
            readonly property bool unselectable: (isReadOnly && !isRpiboot && !isFastbootStorage) || tooSmall
            
            // Accessibility properties
            Accessible.role: Accessible.ListItem
            Accessible.name: dstitem.description + ". " + imageWriter.formatSize(parseFloat(dstitem.size)) + (dstitem.mountpoints.length > 0 ? ". " + qsTr("Mounted as %1").arg(dstitem.mountpoints.join(", ")) : "") + (dstitem.tooSmall ? ". " + root.tooSmallText() : (dstitem.unselectable ? ". " + qsTr("Read-only") : ""))
            Accessible.focusable: true
            Accessible.ignored: false
            Accessible.selectable: !dstitem.unselectable
            // The chosen drive, not the highlight the arrow keys move.
            Accessible.selected: root.chosenDevice !== "" && root.chosenDevice === dstitem.device
            // Switch access and voice control select by action, not by key.
            Accessible.onPressAction: dstitem.activate()

            function activate() {
                if (!dstitem.unselectable) {
                    dstlist.currentIndex = dstitem.index
                    root.selectDstItem(dstitem)
                }
            }

            // Function called by keyboard selection
            function selectDrive() {
                if (!unselectable) {
                    root.selectDstItem(dstitem)
                }
            }
            
            width: dstlist.width
            height: shouldHide ? 0 : Style.scaled(68)
            visible: !shouldHide

            readonly property bool isCurrent: dstlist.currentIndex === dstitem.index
            // Chosen for writing (not just the keyboard cursor)
            readonly property bool isChosen: isCurrent && root.wizardContainer
                                             && root.wizardContainer.selectedStorageName.length > 0
                                             && root.selectedDeviceName === (dstitem.description || dstitem.device)

            Rectangle {
                id: dstbgrect
                anchors.fill: parent
                color: dstitem.isCurrent ? Style.listViewHighlightColor :
                       (dstMouseArea.containsMouse && !dstitem.unselectable ? Style.listViewHoverRowBackgroundColor : "transparent")
                anchors.rightMargin: (dstlist.contentHeight > dstlist.height ? Style.scrollBarWidth : 0)
                Accessible.ignored: true

                // Divider between rows
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: 1
                    color: Style.border
                }
                
                MouseArea {
                    id: dstMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: dstitem.unselectable ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                    enabled: !dstitem.unselectable
                    
                    onClicked: dstitem.activate()
                    
                    onDoubleClicked: {
                        if (!dstitem.unselectable) {
                            // Double-click acts like pressing Return - select and advance
                            dstlist.itemDoubleClicked(dstitem.index, dstitem)
                        }
                    }
                }
                
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.cardPadding
                    anchors.rightMargin: Style.cardPadding
                    spacing: Style.spacingSmallPlus
                    
                    // Storage icon in a rounded tile
                    Rectangle {
                        Layout.preferredWidth: Style.scaled(38)
                        Layout.preferredHeight: Style.scaled(38)
                        radius: Style.controlBorderRadius
                        color: dstitem.isCurrent ? Style.surface : Style.surface2

                        ImIcon {
                            anchors.centerIn: parent
                            size: Style.scaled(20)
                            color: dstitem.isCurrent ? Style.accentText : Style.muted
                            name: dstitem.isFastbootStorage ? (dstitem.fastbootStorageType === "nvme" ? "drive" : "sd-card")
                                : dstitem.isUsb || dstitem.isRpiboot ? "usb"
                                : dstitem.isScsi ? "drive"
                                : "sd-card"
                        }
                    }
                    
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingXXSmall
                        
                        MarqueeText {
                            text: dstitem.description
                            font.pointSize: Style.fontSizeFormLabel
                            font.family: Style.fontFamily
                            font.weight: Style.fontWeightMedium
                            color: dstitem.unselectable ? Style.muted : Style.text
                            Layout.fillWidth: true
                            Accessible.ignored: true
                        }
                        
                        MarqueeText {
                            text: {
                                var t = dstitem.isRpiboot ? qsTr("Ready for USB boot")
                                                          : imageWriter.formatSize(parseFloat(dstitem.size))
                                if (dstitem.mountpoints.length > 0)
                                    t += " · " + qsTr("Mounted as %1").arg(dstitem.mountpoints.join(", "))
                                return t
                            }
                            font.pointSize: Style.fontSizeDescription
                            font.family: Style.fontFamily
                            color: Style.muted
                            Layout.fillWidth: true
                            Accessible.ignored: true
                        }
                    }
                    
                    // Status: selected / too small / read-only
                    ImPill {
                        visible: dstitem.unselectable || dstitem.isChosen
                        kind: dstitem.tooSmall ? "err" : dstitem.unselectable ? "warn" : "neutral"
                        text: dstitem.tooSmall ? root.tooSmallText()
                            : dstitem.unselectable ? qsTr("Read-only")
                            : qsTr("Selected")
                        Accessible.ignored: true
                    }
                }
            }
        }
    }
    
    // True if a drive of this size (bytes) cannot hold the selected image.
    // Always false while the image size is not known (0).
    function isTooSmallForImage(deviceSize) {
        var need = root.wizardContainer ? root.driveImageSize : 0
        var have = parseFloat(deviceSize)
        return need > 0 && have > 0 && have < need
    }

    function tooSmallText() {
        return qsTr("Too small: the image needs %1").arg(imageWriter.formatSize(root.driveImageSize))
    }

    // Storage selection function
    function selectDstItem(dstitem) {
        if (dstitem.unselectable) {
            return
        }

        if (dstitem.isSystem) {
            // Show stern confirmation dialog requiring typing the name
            systemDriveConfirm.driveName = dstitem.description
            systemDriveConfirm.device = dstitem.device
            systemDriveConfirm.deviceSize = dstitem.size
            systemDriveConfirm.sizeStr = ImageWriterSingleton.formatSize(parseFloat(dstitem.size))
            systemDriveConfirm.mountpoints = dstitem.mountpoints
            systemDriveConfirm.open()
            return
        }

        // Fastboot storage devices use setFastbootDevice
        if (dstitem.isFastbootStorage && typeof ImageWriterSingleton.setFastbootDevice === "function") {
            ImageWriterSingleton.setFastbootDevice(dstitem.device, dstitem.size)
        } else if (dstitem.isRpiboot && typeof ImageWriterSingleton.setRpibootDevice === "function") {
            // Pass the chosen storage block-device name through to the rpiboot
            // selection.  After auto-bootstrap into fastboot mode the same
            // string drives both the flash destination and the EEPROM
            // BOOT_ORDER nibble we set post-flash; leaving it unset would
            // silently default to the eMMC.
            ImageWriterSingleton.setRpibootDevice(dstitem.device, dstitem.fastbootBlockDevice || "")
        } else {
            ImageWriterSingleton.setDst(dstitem.device, dstitem.size)
        }
        root.wizardContainer.saveFilePath = ""
        root.wizardContainer.setSaveVariant("")
        root.wizardContainer.saveCompressed = false
        root.saveFileError = ""
        selectedDeviceName = dstitem.description || dstitem.device
        root.wizardContainer.selectedStorageName = dstitem.description || dstitem.device
        // Drives the org-mode branch in the Pi Connect customisation step
        // (device-identity registration vs. auth-key minting).  rpiboot
        // bootstraps into fastboot before the flash, so it counts as
        // fastboot for this purpose.
        root.wizardContainer.targetIsFastboot =
            dstitem.isFastbootStorage === true || dstitem.isRpiboot === true
        // Drop any auth key we minted for a previous target choice.
        // No-op on first selection or if the runtime token came from
        // the user-token flow.
        if (typeof ImageWriterSingleton.discardOrgMintedConnectToken === "function")
            ImageWriterSingleton.discardOrgMintedConnectToken()

        // Does not advance; Next is for that.
    }
    
    // Select drive by model index (used when delegate item is not available,
    // e.g., when using screen readers where itemAtIndex() returns null)
    function selectDriveByIndex(index) {
        var model = ImageWriterSingleton.getDriveList()
        if (!model || index < 0 || index >= model.rowCount()) {
            return
        }
        
        var modelIndex = model.index(index, 0)
        if (!modelIndex || !modelIndex.valid) {
            return
        }
        
        // Role values from DriveListModel (Qt::UserRole + 1, etc.)
        var deviceRole = 0x101
        var descriptionRole = 0x102
        var sizeRole = 0x103
        var isReadOnlyRole = 0x106
        var isSystemRole = 0x107
        var mountpointsRole = 0x108
        var isFastbootStorageRole = 0x10B

        var isReadOnly = model.data(modelIndex, isReadOnlyRole)
        if (isReadOnly) {
            return  // Can't select read-only devices
        }
        if (root.isTooSmallForImage(model.data(modelIndex, sizeRole))) {
            return  // Can't select devices the image does not fit on
        }

        var isSystem = model.data(modelIndex, isSystemRole)
        var device = model.data(modelIndex, deviceRole)
        var description = model.data(modelIndex, descriptionRole)
        var size = model.data(modelIndex, sizeRole)
        var mountpoints = model.data(modelIndex, mountpointsRole) || []
        var isFastbootStorage = model.data(modelIndex, isFastbootStorageRole) || false

        // Create a mock item object with the required properties
        var mockItem = {
            unselectable: isReadOnly,
            isSystem: isSystem,
            isFastbootStorage: isFastbootStorage,
            isRpiboot: false,
            device: device,
            description: description,
            size: size,
            mountpoints: mountpoints
        }
        
        root.selectDstItem(mockItem)
    }

    // Check if a storage item at the given index is selectable (not read-only and not hidden)
    function isStorageItemSelectable(index) {
        var model = ImageWriterSingleton.getDriveList()
        if (!model || index < 0 || index >= model.rowCount()) {
            return false
        }
        
        var sizeRole = 0x103
        var isReadOnlyRole = 0x106
        var isSystemRole = 0x107
        
        var idx = model.index(index, 0)
        var isReadOnly = model.data(idx, isReadOnlyRole)
        var isSystem = model.data(idx, isSystemRole)
        
        // Item is selectable if it's not read-only, large enough for the image,
        // and either not a system drive or filter is off
        var shouldHide = isSystem && filterSystemDrives.checked
        return !isReadOnly && !shouldHide && !root.isTooSmallForImage(model.data(idx, sizeRole))
    }
    
    // Check if there are any selectable items in the list
    function hasSelectableItems() {
        var model = ImageWriterSingleton.getDriveList()
        if (!model || model.rowCount() === 0) {
            return false
        }
        
        for (var i = 0; i < model.rowCount(); i++) {
            if (isStorageItemSelectable(i)) {
                return true
            }
        }
        return false
    }
    
    // Update storage status properties for accessibility messages
    function updateStorageStatus() {
        var model = ImageWriterSingleton.getDriveList()
        root.hasValidStorageOptions = hasSelectableItems()
        root.hasAnyDevices = model && model.rowCount() > 0

        // Rows that are actually drawn: everything except filtered system drives
        var anyVisible = false
        if (root.hasAnyDevices) {
            for (var r = 0; r < model.rowCount(); r++) {
                var isSys = model.data(model.index(r, 0), 0x107)
                if (!(isSys && filterSystemDrives.checked)) {
                    anyVisible = true
                    break
                }
            }
        }
        root.hasAnyVisibleRows = anyVisible
        
        // Check if we only have read-only devices
        if (root.hasAnyDevices && !root.hasValidStorageOptions) {
            var isReadOnlyRole = 0x106
            var allReadOnly = true
            for (var i = 0; i < model.rowCount(); i++) {
                var idx = model.index(i, 0)
                var isReadOnly = model.data(idx, isReadOnlyRole)
                if (!isReadOnly) {
                    allReadOnly = false
                    break
                }
            }
            root.hasOnlyReadOnlyDevices = allReadOnly
        } else {
            root.hasOnlyReadOnlyDevices = false
        }
    }
    
    // Get the storage status message for accessibility
    function getStorageStatusMessage() {
        // Check for enumeration error first
        if (root.enumerationErrorMessage.length > 0) {
            return qsTr("Could not list storage devices: %1. This may be a permissions issue. Try running the application with administrator privileges.").arg(root.enumerationErrorMessage)
        } else if (!root.hasAnyDevices) {
            return qsTr("No storage devices found. Please connect a storage device to continue.")
        } else if (root.hasOnlyReadOnlyDevices) {
            if (filterSystemDrives.checked) {
                return qsTr("No valid storage devices are currently available. All visible devices are read-only. Try connecting a new storage device, or uncheck 'Exclude system drives' to show hidden system drives.")
            } else {
                return qsTr("No valid storage devices are currently available. All devices are read-only. Please connect a writable storage device to continue.")
            }
        } else {
            return qsTr("No valid storage devices are currently available. Uncheck 'Exclude system drives' to show hidden system drives, or connect a new storage device.")
        }
    }
    // Stern confirmation when disabling system drive filtering
    ConfirmUnfilterDialog {
        id: confirmUnfilterPopup
        objectName: "confirmUnfilterPopup"
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onConfirmed: {
            // user chose to disable filter; leave checkbox unchecked
            // updateStorageStatus will be called via onCheckedChanged
        }
        onCancelled: {
            // Re-enable the filter checkbox and keep system drives hidden
            filterSystemDrives.checked = true
            // updateStorageStatus will be called via onCheckedChanged
        }
        onClosed: {
            if (filterSystemDrives.checked === false) {
                dstlist.forceActiveFocus()
            } else {
                filterSystemDrives.forceActiveFocus()
            }
        }
    }

    FullDiskAccessDialog {
        id: fullDiskAccessDialog
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onGranted: root.accessGranted()
    }

    // Confirmation when selecting a system drive: type the exact name
    ConfirmSystemDriveDialog {
        id: systemDriveConfirm
        objectName: "systemDriveConfirmDialog"
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onConfirmed: {
            root.imageWriter.setDst(systemDriveConfirm.device, systemDriveConfirm.deviceSize)
            root.wizardContainer.saveFilePath = ""
            root.wizardContainer.setSaveVariant("")
        root.wizardContainer.saveCompressed = false
            root.saveFileError = ""
            root.selectedDeviceName = systemDriveConfirm.driveName || systemDriveConfirm.device
            root.wizardContainer.selectedStorageName = systemDriveConfirm.driveName || systemDriveConfirm.device
            root.wizardContainer.targetIsFastboot = false
            if (typeof ImageWriterSingleton.discardOrgMintedConnectToken === "function")
                ImageWriterSingleton.discardOrgMintedConnectToken()
            // Re-enable filtering after selection via confirmation path
            filterSystemDrives.checked = true
            // updateStorageStatus will be called via onCheckedChanged
            // Auto-advance after explicit confirmation on a system drive
            root.next()
        }
        onCancelled: {
            // no-op
        }
    }
} 
