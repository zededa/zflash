/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2020 Raspberry Pi Ltd
 */

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Templates as T
import QtQuick.Layouts
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root
    
    required property ImageWriter imageWriter
    required property var wizardContainer
    
    title: qsTr("Choose a destination")
    readonly property bool fileMode: destinationTabs.currentIndex === 1
    property bool changingFile: false
    showForwardArrow: true
    nextButtonText: wizardContainer.writeAnotherMode ? qsTr("Review choices") : qsTr("Configure device")
    showNextButton: true
    nextButtonEnabled: fileMode
        ? wizardContainer.saveToFile && !changingFile && !saveFileError
        : wizardContainer.selectedDeviceId.length > 0 && !enumerationErrorMessage
    initialFocusItem: fileMode ? fileTab : driveTab

    // Forward the nextClicked signal as next() function
    // Only auto-advance if no system drive confirmation dialog is needed
    function next() {
        root.nextClicked()
    }
    
    function conditionalNext() {
        if (root.fileMode || !root.nextButtonEnabled || !isStorageItemSelectable(dstlist.currentIndex)) return
        var row = dstlist.model.get(dstlist.currentIndex)
        if (!row.isSystem && row.device === wizardContainer.selectedDeviceId)
            root.nextClicked()
    }

    property alias dstlist: dstlist
    property bool hasValidStorageOptions: false
    property bool hasOnlyReadOnlyDevices: false
    property string enumerationErrorMessage: ""
    // True while the list shows at least one row (selectable or not)
    property bool hasAnyVisibleRows: false
    
    Component.onCompleted: {
        destinationTabs.setCurrentIndex(root.wizardContainer.saveToFile ? 1 : 0)
        root.registerFocusGroup("destination", function() {
            var items = [driveTab, fileTab, filterSystemDrives, dstlist, saveAsFileButton]
            for (var i = 0; i < formatRepeater.count; ++i)
                items.push(formatRepeater.itemAt(i))
            return items
        }, 0)

        root.enumerationErrorMessage = root.imageWriter.getDriveList().lastError || ""
        root.updateStorageStatus()
        if (root.wizardContainer.selectedDeviceId.length) {
            var model = root.imageWriter.getDriveList()
            for (var i = 0; i < model.rowCount(); ++i) {
                if (model.get(i).device === root.wizardContainer.selectedDeviceId) {
                    dstlist.currentIndex = i
                    dstlist.positionViewAtIndex(i, ListView.Contain)
                    break
                }
            }
        }
    }
    
    // Watch for device removal - when selectedStorageName becomes empty, clear the currentIndex
    // This ensures that when a device is re-inserted, it won't appear highlighted but not actually selected
    Connections {
        target: root.wizardContainer
        function onSelectedStorageNameChanged() {
            if (!root.wizardContainer.selectedStorageName) {
                // Device was removed - clear the visual selection and ensure next button is disabled
                dstlist.currentIndex = -1
                root.saveFileError = ""
                root.changingFile = false
            }
        }
    }
    
    // Watch for drive enumeration errors from the model
    // This handles cases where the OS can't enumerate drives (permissions, driver issues, etc.)
    Connections {
        target: root.imageWriter ? root.imageWriter.getDriveList() : null
        function onEnumerationError(errorMessage) {
            root.enumerationErrorMessage = errorMessage || ""
            if (errorMessage && !root.wizardContainer.saveToFile)
                root.wizardContainer.clearDestination()
            if (errorMessage) {
                console.warn("Drive enumeration error:", errorMessage)
            }
        }
    }
    
    // The software renderer needs an opaque backing for a clipped layer.
    component ScrollBackground: Rectangle {
        anchors.fill: parent
        z: -1
        visible: parent.layer.enabled
        color: Style.mainBackgroundColor
    }

    // Content
    content: [
    ColumnLayout {
        anchors.fill: parent
        spacing: Style.spacingSmallPlus

        GridLayout {
            id: destinationHeader
            Layout.fillWidth: true
            columns: width < driveTab.implicitWidth + fileTab.implicitWidth + destinationTabs.spacing
                           + filterSystemDrives.implicitWidth + columnSpacing ? 1 : 2
            columnSpacing: Style.spacingLarge
            rowSpacing: Style.spacingXSmall

            TabBar {
                id: destinationTabs
                Layout.fillWidth: true
                spacing: Style.scaled(26)
                Accessible.name: qsTr("Destination type")
                onCurrentIndexChanged: {
                    root.changingFile = false
                    Qt.callLater(root.rebuildFocusOrder)
                }
                background: Item {
                    Rectangle {
                        height: 1
                        width: destinationHeader.width
                        anchors.bottom: parent.bottom
                        color: Style.border
                    }
                }
                ImTabButton { id: driveTab; text: qsTr("USB drive"); iconName: "drive" }
                ImTabButton { id: fileTab; text: qsTr("Save as a file"); iconName: "folder" }
            }

            ImSwitch {
                id: filterSystemDrives
                visible: !root.fileMode
                Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                checked: true
                text: qsTr("Exclude system drives")
                contentItem: Text {
                    text: filterSystemDrives.text
                    font.family: Style.fontFamily
                    font.pixelSize: Style.scaled(13)
                    color: Style.muted
                    verticalAlignment: Text.AlignVCenter
                    Accessible.ignored: true
                }
                Accessible.description: qsTr("Turn off to include system drives in the list.")

                onToggled: {
                    if (checked)
                        return
                    if (root.wizardContainer && root.wizardContainer.disableWarnings) {
                        dstlist.forceActiveFocus()
                    } else {
                        // Keep the list filtered until the user confirms.
                        checked = true
                        confirmUnfilterPopup.open()
                    }
                }

                // Update storage status whenever checked state changes (from any source)
                onCheckedChanged: {
                    if (checked && root.wizardContainer.selectedSystemDrive)
                        root.wizardContainer.clearDestination()
                    // Defer the update to allow the model to update first
                    Qt.callLater(root.updateStorageStatus)
                }
            }
        }

        ImBanner {
            Layout.fillWidth: true
            visible: !root.fileMode && root.enumerationErrorMessage.length > 0
            kind: "err"
            text: qsTr("Could not list storage devices: %1").arg(root.enumerationErrorMessage)
            Accessible.role: Accessible.AlertMessage
            Accessible.name: qsTr("Error: Could not list storage devices. %1").arg(root.enumerationErrorMessage)
        }

        ImBanner {
            Layout.fillWidth: true
            text: root.fileMode ? root.saveFileError : root.wizardContainer.destinationNotice
            visible: text.length > 0
            kind: root.fileMode ? "err" : "info"
        }

        SelectionListView {
            id: dstlist
            visible: !root.fileMode
            // Keep vector icons inside the viewport on the software renderer.
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software && contentHeight > height
            ScrollBackground { parent: dstlist }
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.maximumHeight: Layout.preferredHeight
            Layout.preferredHeight: root.hasAnyVisibleRows ? contentHeight : Style.scaled(310)
            Layout.minimumHeight: root.hasAnyVisibleRows ? Style.scaled(72) : emptyState.implicitHeight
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
                        if (!root.fileMode && root.nextButtonEnabled && item && !item.isSystem && item.isChosen) {
                            root.nextClicked()
                        }
                    })
                }
            }

            // Update storage status when device list changes
            onCountChanged: {
                root.updateStorageStatus()
            }
            
            Column {
                id: emptyState
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 2 * Style.cardPadding)
                spacing: Style.spacingTiny
                visible: !root.hasAnyVisibleRows && !root.enumerationErrorMessage
                Accessible.role: Accessible.StatusBar
                Accessible.name: emptyTitle.text + ". " + emptyDetail.text

                ImIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "drive"
                    color: Style.muted
                    size: Style.scaled(36)
                    strokeWidth: 1.7
                    Accessible.ignored: true
                }
                Text {
                    id: emptyTitle
                    width: parent.width
                    text: qsTr("No USB drives found")
                    font.family: Style.fontFamily
                    font.weight: Style.fontWeightSemiBold
                    font.pixelSize: Style.scaled(18)
                    color: Style.text
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Accessible.ignored: true
                }
                Text {
                    id: emptyDetail
                    width: parent.width
                    text: root.getStorageStatusMessage()
                    font.family: Style.fontFamily
                    font.pixelSize: Style.scaled(14)
                    color: Style.muted
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Accessible.ignored: true
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !root.fileMode && root.hasAnyVisibleRows
            spacing: Style.spacingTiny
            ImIcon {
                name: "alert"
                color: Style.muted
                size: Style.scaled(15)
                Accessible.ignored: true
            }
            Text {
                Layout.fillWidth: true
                text: root.driveImageSize > 0
                      ? qsTr("The selected image takes %1 on the drive. Everything on the drive you choose will be erased.")
                            .arg(root.imageWriter.formatSize(root.driveImageSize))
                      : qsTr("Flashing will erase everything on the drive you select.")
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
                color: Style.muted
                wrapMode: Text.WordWrap
            }
        }

        ImButton {
            id: saveAsFileButton
            readonly property var file: root.wizardContainer.saveFileInfo
            visible: root.fileMode && !!file
            onVisibleChanged: Qt.callLater(root.rebuildFocusOrder)
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredWidth: 0
            Layout.preferredHeight: Math.max(Style.scaled(54), implicitHeight)
            verticalPadding: Style.spacingMedium
            leftPadding: Style.spacingXSmall
            rightPadding: Style.spacingXSmall
            text: root.changingFile ? CommonStrings.cancel : qsTr("Change file…")
            background: Rectangle {
                radius: Style.controlBorderRadius
                color: saveAsFileButton.hovered || saveAsFileButton.visualFocus ? Style.accentSoft : "transparent"
            }
            contentItem: RowLayout {
                spacing: Style.spacingSmallPlus
                ImIcon {
                    name: "folder"
                    color: Style.accentText
                    size: Style.scaled(22)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    spacing: Style.spacingXXSmall
                    Text {
                        Layout.fillWidth: true
                        text: saveAsFileButton.file?.name ?? ""
                        textFormat: Text.PlainText
                        font.family: Style.fontFamily
                        font.weight: Style.fontWeightSemiBold
                        font.pointSize: Style.fontSizeSm
                        color: Style.text
                        elide: Text.ElideMiddle
                    }
                    Text {
                        Layout.fillWidth: true
                        text: saveAsFileButton.file?.folder ?? ""
                        textFormat: Text.PlainText
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeDescription
                        color: Style.muted
                        elide: Text.ElideMiddle
                    }
                    FileReplacementWarning { visible: saveAsFileButton.file?.exists ?? false }
                }
                Text {
                    text: root.changingFile ? CommonStrings.cancel : qsTr("Change…")
                    font.family: Style.fontFamily
                    font.weight: Style.fontWeightSemiBold
                    font.pointSize: Style.fontSizeSm
                    color: Style.accentText
                }
            }
            accessibleDescription: root.wizardContainer.saveFilePath
            onClicked: {
                var formats = root.saveFormats()
                if (formats.length === 1)
                    root.chooseImageFile(formats[0].id)
                else
                    root.changingFile = !root.changingFile
            }
        }

        Flickable {
            id: formatPane
            visible: root.fileMode && (!root.wizardContainer.saveToFile || root.changingFile)
            layer.enabled: GraphicsInfo.api === GraphicsInfo.Software && contentHeight > height
            ScrollBackground { parent: formatPane }
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredHeight: contentHeight
            Layout.maximumHeight: contentHeight
            clip: true
            contentWidth: width
            contentHeight: formatList.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            ScrollBar.vertical: ImScrollBar { policy: ScrollBar.AsNeeded }
            onVisibleChanged: {
                contentY = 0
                Qt.callLater(root.rebuildFocusOrder)
            }

            ColumnLayout {
                id: formatList
                width: Math.max(0, formatPane.width - (formatPane.contentHeight > formatPane.height ? Style.scrollBarWidth : 0))
                spacing: 0

                Text {
                    visible: formatRepeater.count > 1
                    Layout.fillWidth: true
                    Layout.topMargin: Style.spacingSmall
                    text: qsTr("Choose a file format")
                    font.family: Style.fontFamily
                    font.weight: Style.fontWeightSemiBold
                    font.pixelSize: Style.scaled(18)
                    color: Style.text
                    Accessible.role: Accessible.Heading
                }
                Text {
                    visible: formatRepeater.count > 1
                    Layout.fillWidth: true
                    Layout.topMargin: Style.spacingXSmall
                    Layout.bottomMargin: Style.spacingSmall
                    text: qsTr("Your configuration will be included in the file.")
                    font.family: Style.fontFamily
                    font.pixelSize: Style.scaled(14)
                    color: Style.muted
                    wrapMode: Text.WordWrap
                }

                Repeater {
                    id: formatRepeater
                    model: root.saveFormats()
                    onCountChanged: Qt.callLater(root.rebuildFocusOrder)

                    T.AbstractButton {
                        id: formatRow
                        required property int index
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        implicitHeight: formatText.implicitHeight + topPadding + bottomPadding
                        verticalPadding: root.compact ? Style.spacingSmall : Style.spacingMedium
                        horizontalPadding: Style.spacingXSmall
                        activeFocusOnTab: true
                        focusPolicy: Qt.TabFocus
                        hoverEnabled: true
                        onClicked: root.chooseImageFile(modelData.id)
                        Keys.onReturnPressed: clicked()
                        Keys.onEnterPressed: clicked()
                        onActiveFocusChanged: {
                            if (!activeFocus) return
                            if (y < formatPane.contentY)
                                formatPane.contentY = y
                            else if (y + height > formatPane.contentY + formatPane.height)
                                formatPane.contentY = y + height - formatPane.height
                        }

                        background: Rectangle {
                            color: formatRow.hovered ? Style.surface : "transparent"
                            border.width: formatRow.visualFocus ? Style.focusOutlineWidth : 0
                            border.color: Style.focusOutlineColor
                            Rectangle {
                                visible: formatRow.index > 0
                                width: parent.width
                                height: 1
                                color: Style.border
                            }
                        }
                        contentItem: RowLayout {
                            spacing: Style.spacingMedium
                            ImIcon {
                                name: "file"
                                size: Style.scaled(20)
                                color: Style.muted
                            }
                            ColumnLayout {
                                id: formatText
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                spacing: Style.spacingXSmall
                                Text {
                                    text: formatRow.modelData.title
                                    font.family: Style.fontFamily
                                    font.pixelSize: Style.scaled(16)
                                    font.weight: Style.fontWeightSemiBold
                                    color: Style.text
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: formatRow.modelData.detail
                                    font.family: Style.fontFamily
                                    font.pixelSize: Style.scaled(14)
                                    color: Style.muted
                                    wrapMode: Text.WordWrap
                                    Layout.fillWidth: true
                                }
                            }
                            ImIcon {
                                name: "chevron-down"
                                rotation: -90
                                color: Style.muted
                                size: Style.scaled(16)
                            }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.title
                        Accessible.description: modelData.detail
                        Accessible.onPressAction: clicked()
                    }
                }
            }
        }
        Item { Layout.fillHeight: true; Layout.preferredHeight: 0 }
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
        if (w.useLocalImage && root.imageWriter.sameImageFile(w.eveLocalImagePath, path, format.id === "zst")) {
            w.clearDestination()
            root.saveFileError = qsTr("That is the image file being read. Choose another name or folder.")
            return
        }
        // Which file of the release is saved, and whether it is compressed
        w.setSaveVariant(format.id === "iso" && !root.sourceIsIso() ? "iso" : format.id === "nettar" ? "nettar" : "")
        w.saveCompressed = format.id === "zst"
        root.saveFileError = ""
        root.imageWriter.setDstFile(path, w.saveCompressed)
        w.selectedDeviceId = ""
        w.selectedSystemDrive = false
        w.selectedStorageDetail = ""
        w.destinationNotice = ""
        dstlist.currentIndex = -1
        // Picking the same name again can still change whether it exists.
        if (w.saveFilePath === path)
            w.refreshSaveFileInfo()
        else
            w.saveFilePath = path
        w.selectedStorageName = qsTr("File %1").arg(fileName)
        root.changingFile = false
        destinationTabs.setCurrentIndex(1)
        saveAsFileButton.forceActiveFocus()
    }

    ImSaveFileDialog {
        id: saveImageDialog
        parent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : Overlay.overlay
        anchors.centerIn: parent
        imageWriter: root.imageWriter
        dialogTitle: qsTr("Save the image as")
        onAccepted: {
            var s = root.imageWriter.localFilePath(selectedFile)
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
            readonly property bool unselectable: !root.eligible(dstitem)
            
            // Accessibility properties
            Accessible.role: Accessible.ListItem
            Accessible.name: dstitem.description + " " + dstitem.device + ". " + imageWriter.formatSize(parseFloat(dstitem.size)) + (dstitem.mountpoints.length > 0 ? ". " + qsTr("Mounted as %1").arg(dstitem.mountpoints.join(", ")) : "") + (dstitem.tooSmall ? ". " + root.tooSmallText() : (dstitem.unselectable ? ". " + qsTr("Read-only") : ""))
            Accessible.focusable: true
            Accessible.ignored: false
            
            // Function called by keyboard selection
            function selectDrive() {
                if (!unselectable) {
                    root.selectDstItem(dstitem)
                }
            }
            
            width: dstlist.width
            height: shouldHide ? 0 : Style.scaled(72)
            visible: !shouldHide

            readonly property bool isCurrent: dstlist.currentIndex === dstitem.index
            // Chosen for writing (not just the keyboard cursor)
            readonly property bool isChosen: !shouldHide && !unselectable
                && root.wizardContainer.selectedDeviceId === device
            Accessible.selected: isChosen

            Rectangle {
                id: dstbgrect
                anchors.fill: parent
                anchors.rightMargin: dstlist.contentHeight > dstlist.height ? Style.scrollBarWidth : 0

                color: dstMouseArea.containsMouse && !dstitem.unselectable ? Style.surface : "transparent"
                border.width: dstitem.isCurrent && dstlist.activeFocus && !dstitem.isChosen ? Style.focusOutlineWidth : 0
                border.color: Style.focusOutlineColor
                Accessible.ignored: true

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Style.border
                }

                MouseArea {
                    id: dstMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: dstitem.unselectable ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                    enabled: !dstitem.unselectable
                    
                    onClicked: {
                        if (!dstitem.unselectable) {
                            dstlist.currentIndex = dstitem.index
                            root.selectDstItem(dstitem)
                        }
                    }
                    
                    onDoubleClicked: {
                        if (!dstitem.unselectable) {
                            // Double-click acts like pressing Return - select and advance
                            dstlist.itemDoubleClicked(dstitem.index, dstitem)
                        }
                    }
                }
                
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Style.spacingXSmall
                    anchors.rightMargin: Style.spacingXSmall
                    spacing: Style.spacingLarge

                    ImIcon {
                        size: Style.scaled(21)
                        color: dstitem.isChosen ? Style.accentText : Style.muted
                        name: dstitem.isFastbootStorage ? (dstitem.fastbootStorageType === "nvme" ? "drive" : "sd-card")
                            : dstitem.isUsb || dstitem.isRpiboot ? "usb"
                            : dstitem.isScsi ? "drive"
                            : "sd-card"
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingXXSmall
                        
                        MarqueeText {
                            text: dstitem.description || dstitem.device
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
                                if (dstitem.isUsb)
                                    t += " · USB"
                                if (dstitem.device)
                                    t += " · " + dstitem.device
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
                    
                    Text {
                        visible: dstitem.unselectable
                        Layout.maximumWidth: dstbgrect.width * 0.41
                        text: dstitem.tooSmall ? root.tooSmallText() : qsTr("Read-only")
                        wrapMode: Text.WordWrap
                        horizontalAlignment: Text.AlignRight
                        font.family: Style.fontFamily
                        font.pointSize: Style.fontSizeDescription
                        color: dstitem.tooSmall ? Style.err : Style.warn
                        Accessible.ignored: true
                    }
                    Rectangle {
                        visible: !dstitem.unselectable
                        implicitWidth: Style.scaled(18)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: dstitem.isChosen ? Style.accent : "transparent"
                        border.width: dstitem.isChosen ? 0 : 1
                        border.color: Style.muted
                        ImIcon {
                            anchors.centerIn: parent
                            visible: dstitem.isChosen
                            name: "check"
                            color: Style.accentContrast
                            size: Style.scaled(15)
                        }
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
        if (!eligible(dstitem)) {
            return
        }

        if (dstitem.isSystem) {
            // Show stern confirmation dialog requiring typing the name
            systemDriveConfirm.driveName = dstitem.description
            systemDriveConfirm.device = dstitem.device
            systemDriveConfirm.deviceSize = dstitem.size
            systemDriveConfirm.sizeStr = imageWriter.formatSize(parseFloat(dstitem.size))
            systemDriveConfirm.mountpoints = dstitem.mountpoints
            systemDriveConfirm.open()
            return
        }

        // Fastboot storage devices use setFastbootDevice
        if (dstitem.isFastbootStorage && typeof imageWriter.setFastbootDevice === "function") {
            imageWriter.setFastbootDevice(dstitem.device, dstitem.size)
        } else if (dstitem.isRpiboot && typeof imageWriter.setRpibootDevice === "function") {
            imageWriter.setRpibootDevice(dstitem.device)
        } else if (!imageWriter.selectDrive(dstitem.device, dstitem.size, false)) {
            root.wizardContainer.clearDestination(qsTr("The drive changed. Choose it again."))
            return
        }
        root.wizardContainer.saveFilePath = ""
        root.wizardContainer.setSaveVariant("")
        root.wizardContainer.saveCompressed = false
        root.saveFileError = ""
        root.wizardContainer.selectedDeviceId = dstitem.device
        root.wizardContainer.selectedSystemDrive = false
        root.wizardContainer.destinationNotice = ""
        root.wizardContainer.selectedStorageName = dstitem.description || dstitem.device
        root.wizardContainer.selectedStorageDetail = dstitem.isRpiboot ? qsTr("Ready for USB boot")
            : imageWriter.formatSize(parseFloat(dstitem.size)) + (dstitem.isUsb ? " · USB" : "") + " · " + dstitem.device

    }
    
    function selectDriveByIndex(index) {
        if (isStorageItemSelectable(index))
            root.selectDstItem(dstlist.model.get(index))
    }

    function eligible(item) {
        if (item.isSystem && filterSystemDrives.checked) return false
        return item.isRpiboot || item.isFastbootStorage ||
               (!item.isReadOnly && !root.isTooSmallForImage(item.size))
    }

    function isStorageItemSelectable(index) {
        var model = root.imageWriter.getDriveList()
        return model && index >= 0 && index < model.rowCount() && eligible(model.get(index))
    }

    function updateStorageStatus() {
        var model = root.imageWriter.getDriveList()
        var visibleRows = false
        var selectable = false
        var allReadOnly = true
        for (var i = 0; i < model.rowCount(); ++i) {
            var item = model.get(i)
            if (item.isSystem && filterSystemDrives.checked) continue
            visibleRows = true
            if (!item.isReadOnly) allReadOnly = false
            if (eligible(item)) selectable = true
        }
        root.hasAnyVisibleRows = visibleRows
        root.hasValidStorageOptions = selectable
        root.hasOnlyReadOnlyDevices = visibleRows && allReadOnly
    }

    function getStorageStatusMessage() {
        if (enumerationErrorMessage) return enumerationErrorMessage
        if (hasOnlyReadOnlyDevices) return qsTr("These drives are read-only. Connect a writable USB drive.")
        if (hasAnyVisibleRows && !hasValidStorageOptions) return tooSmallText()
        if (driveImageSize > 0)
            return qsTr("Connect a writable drive with at least %1 of usable space.").arg(imageWriter.formatSize(driveImageSize))
        return qsTr("Connect a writable drive to see it here.")
    }

    // Stern confirmation when disabling system drive filtering
    ConfirmUnfilterDialog {
        id: confirmUnfilterPopup
        imageWriter: root.imageWriter
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onConfirmed: filterSystemDrives.checked = false
        onClosed: {
            if (filterSystemDrives.checked === false) {
                dstlist.forceActiveFocus()
            } else {
                filterSystemDrives.forceActiveFocus()
            }
        }
    }

    // Confirmation when selecting a system drive: type the exact name
    ConfirmSystemDriveDialog {
        id: systemDriveConfirm
        imageWriter: root.imageWriter
        overlayParent: root.wizardContainer && root.wizardContainer.overlayRootRef ? root.wizardContainer.overlayRootRef : (root.Window.window ? root.Window.window.overlayRootItem : null)
        onConfirmed: {
            var w = root.wizardContainer
            if (filterSystemDrives.checked ||
                !root.imageWriter.selectDrive(systemDriveConfirm.device, systemDriveConfirm.deviceSize, true)) {
                w.clearDestination(qsTr("The drive changed. Choose it again."))
                return
            }
            w.saveFilePath = ""
            w.setSaveVariant("")
            w.saveCompressed = false
            root.saveFileError = ""
            w.destinationNotice = ""
            w.selectedDeviceId = systemDriveConfirm.device
            w.selectedSystemDrive = true
            w.selectedStorageName = systemDriveConfirm.driveName || systemDriveConfirm.device
            w.selectedStorageDetail = systemDriveConfirm.sizeStr + " · " + systemDriveConfirm.device
            root.next()
        }
        onCancelled: {
            // no-op
        }
    }
} 
