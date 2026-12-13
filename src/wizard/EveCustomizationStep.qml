/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2025-2026 ZEDEDA, Inc.
 *
 * Step 2 — EVE-OS device configuration.
 *
 * Two views of one set of settings (WizardContainer.eveConfig):
 *   Simple    controller, WiFi, "my network uses a proxy"
 *   Advanced  everything, in sections that open and close
 * Settings made in Advanced stay in effect in Simple, which says so.
 */

pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../qmlcomponents"

import RpiImager

WizardStepBase {
    id: root

    required property ImageWriter imageWriter
    required property var wizardContainer

    title: qsTr("Configure your device")
    subtitle: !root.advanced && !root.cfg.wifiSsid && !root.cfg.wifiPassword &&
              !root.cfg.proxyEnabled && !root.cfg.proxyInspects && !root.customController &&
              root.wizardContainer.eveControllerChoice < 0 && !root.wizardContainer.eveAdvancedSettings().length
              ? qsTr("To use the defaults, continue to Review choices.")
              : qsTr("Customize how EVE-OS connects on first boot.")
    showForwardArrow: true
    nextButtonText: qsTr("Review choices")

    showBackButton: true
    showNextButton: true
    nextButtonEnabled: true

    readonly property var cfg: wizardContainer.eveConfig
    property bool revealAdvanced: false
    readonly property bool advanced: revealAdvanced || wizardContainer.eveConfigMode === "advanced"
    readonly property var controllers: wizardContainer.eveKnownControllers
    readonly property bool customController: wizardContainer.eveControllerChoice === controllers.length
    // A bootstrap config from the controller replaces the network settings
    // An installer ISO takes the configuration, but not the installer options
    readonly property bool isIso: wizardContainer.eveIsIsoImage
    // The console choice names the serial port ttyS0, which is right for PCs
    // and for the OnLogic FR201 only: "yes" for those, "no" for other boards
    // of a downloaded release, "maybe" for a local image (unknown board).
    readonly property string consoleChoice: wizardContainer.useLocalImage ? "maybe"
        : (wizardContainer.eveArch === "amd64" || (cfg.hardware || "").length > 0) ? "yes" : "no"

    // How the device finds the proxy: "address" | "wpad" | "pacUrl" | "pacFile"
    readonly property string proxyMethod: cfg.proxyMethod || "address"
    readonly property bool bootstrapActive: cfg.bootstrapConfigPath.length > 0
    // FR201 is a Compute Module 4 board: arm64 only. A local file is not checked.
    // Message from the last check of the settings; "" if they are fine
    property string configError: ""

    // ── Settings ──────────────────────────────────────────────────────────────

    function setCfg(key, value) {
        // A new object each time, so that everything bound to cfg follows
        var c = Object.assign({}, root.wizardContainer.eveConfig)
        c[key] = value
        root.wizardContainer.eveConfig = c
        root.configError = ""
    }

    // The validator returns a stable field key, independent of translations.
    // Reveal hidden controls without changing the saved Simple/Advanced preference.
    function findControl(item, key) {
        if (!item) return null
        if (item.objectName === key) return item
        for (var i = 0; i < item.children.length; ++i) {
            var result = findControl(item.children[i], key)
            if (result) return result
        }
        return null
    }

    function revealField(key) {
        if (!key) return
        if (!findControl(fields.item, key))
            revealAdvanced = true
        Qt.callLater(function() {
            var section = findControl(fields.item, key.split(".")[0])
            if (section) section.expanded = true
            Qt.callLater(function() {
                var field = findControl(fields.item, key) || section
                if (!field) return
                var control = field.chooseButton || field.header || field
                control.forceActiveFocus(Qt.TabFocusReason)
                var top = field.mapToItem(formColumn, 0, 0).y
                formFlickable.contentY = Math.max(0, Math.min(top - Style.scaled(45),
                    formFlickable.contentHeight - formFlickable.height))
            })
        })
    }

    // Called by the wizard before it leaves this step
    function checkConfig() {
        var issue = root.wizardContainer.configIssue()
        root.configError = issue.message
        if (issue.message.length > 0)
            root.revealField(issue.field)
        return !issue.message.length
    }

    // ── Files ─────────────────────────────────────────────────────────────────

    readonly property string certFilter: qsTr("Certificates (*.pem *.crt *.cer *.der);;All files (*)")

    function pickFile(title, filter, callback) {
        if (root.imageWriter.nativeFileDialogAvailable()) {
            var path = root.imageWriter.getNativeOpenFileName(title, "", filter)
            if (path)
                callback(path)
        } else {
            fallbackDialog.dialogTitle = title
            fallbackDialog.nameFilters = filter.split(";;")
            fallbackDialog.picked = callback
            fallbackDialog.open()
        }
    }

    // What to say under a chosen certificate file
    function certDetail(path) {
        if (!path)
            return { text: "", kind: "" }
        var info = root.imageWriter.certificateInfo(path)
        if (!info.ok)
            return { text: info.error || qsTr("This file cannot be used."), kind: "err" }
        var name = info.subject || ""
        if (info.count > 1)
            name = name ? qsTr("%1 and %2 more").arg(name).arg(info.count - 1) : qsTr("%1 certificates").arg(info.count)
        if (info.expired)
            return { text: (name ? name + " · " : "") + qsTr("expired on %1").arg(info.expires), kind: "warn" }
        if (info.expires)
            return { text: (name ? name + " · " : "") + qsTr("valid until %1").arg(info.expires), kind: "" }
        return { text: name, kind: "" }
    }

    // ── Network interfaces (Advanced) ─────────────────────────────────────────
    // Kept in a ListModel while the page is open, so that typing in a field
    // does not rebuild the rows; every change is copied into eveConfig.

    ListModel { id: ifaceModel }

    function loadInterfaces() {
        ifaceModel.clear()
        var list = root.cfg.interfaces || []
        for (var i = 0; i < list.length; i++) {
            var f = list[i]
            var vlans = []
            var given = f.vlans || []
            for (var j = 0; j < given.length; j++) {
                var v = given[j]
                vlans.push({ tag: "" + (v.tag || ""), mode: v.mode || "dhcp", isMgmt: !!v.isMgmt,
                             ip: v.ip || "", gateway: v.gateway || "", dns: v.dns || "" })
            }
            ifaceModel.append({ ifName: f.ifName || "", mode: f.mode || "dhcp", isMgmt: f.isMgmt !== false,
                                ip: f.ip || "", gateway: f.gateway || "", dns: f.dns || "", ntp: f.ntp || "",
                                vlans: vlans })
        }
    }

    function syncInterfaces() {
        var list = []
        for (var i = 0; i < ifaceModel.count; i++) {
            var f = ifaceModel.get(i)
            var vlans = []
            for (var j = 0; j < f.vlans.count; j++) {
                var v = f.vlans.get(j)
                vlans.push({ tag: v.tag, mode: v.mode, isMgmt: v.isMgmt, ip: v.ip, gateway: v.gateway, dns: v.dns })
            }
            list.push({ ifName: f.ifName, mode: f.mode, isMgmt: f.isMgmt, ip: f.ip, gateway: f.gateway,
                        dns: f.dns, ntp: f.ntp, vlans: vlans })
        }
        root.setCfg("interfaces", list)
    }

    function setIface(index, key, value) {
        if (ifaceModel.get(index)[key] === value)
            return
        ifaceModel.setProperty(index, key, value)
        root.syncInterfaces()
    }

    function setVlan(index, vlanIndex, key, value) {
        var vlans = ifaceModel.get(index).vlans
        if (vlans.get(vlanIndex)[key] === value)
            return
        vlans.setProperty(vlanIndex, key, value)
        root.syncInterfaces()
    }

    function addInterface() {
        // The first free ethN
        var used = []
        for (var i = 0; i < ifaceModel.count; i++)
            used.push(ifaceModel.get(i).ifName)
        var n = 0
        while (used.indexOf("eth" + n) >= 0)
            n++
        ifaceModel.append({ ifName: "eth" + n, mode: "dhcp", isMgmt: true, ip: "", gateway: "", dns: "", ntp: "", vlans: [] })
        root.syncInterfaces()
    }

    // ── One-line summaries for closed sections ────────────────────────────────

    function countSet(values) {
        var n = 0
        for (var i = 0; i < values.length; i++)
            if (values[i]) n++
        return n
    }

    function badge(n) {
        return n > 0 ? (n === 1 ? qsTr("Set") : qsTr("%1 set").arg(n)) : ""
    }

    function interfacesSummary() {
        var parts = []
        var list = root.cfg.interfaces || []
        for (var i = 0; i < list.length; i++) {
            if (list[i].ifName)
                parts.push(list[i].ifName + " " + (list[i].mode === "static" ? (list[i].ip || qsTr("static")) : qsTr("DHCP")))
        }
        return parts.length > 0 ? parts.join(" · ") : qsTr("EVE-OS default: DHCP on the wired ports")
    }

    function proxySummary() {
        if (!root.cfg.proxyEnabled && !root.cfg.proxyInspects)
            return qsTr("No proxy, no inspection")
        var parts = []
        if (root.cfg.proxyEnabled) {
            if (root.proxyMethod === "wpad") parts.push(qsTr("proxy by automatic discovery"))
            else if (root.proxyMethod === "pacUrl") parts.push(root.cfg.proxyPacUrl ? qsTr("proxy by PAC script") : qsTr("PAC URL not filled in"))
            else if (root.proxyMethod === "pacFile") parts.push(root.cfg.proxyPacFilePath ? qsTr("proxy by PAC file") : qsTr("PAC file not chosen"))
            else parts.push(root.cfg.proxyAddress.includes("@") ? qsTr("Check proxy address") : root.cfg.proxyAddress || qsTr("proxy not filled in"))
        }
        if (root.cfg.proxyInspects)
            parts.push(root.cfg.proxyCertPaths.length === 0 ? qsTr("inspection: no certificate yet")
                                                            : qsTr("inspection"))
        return parts.join(" · ")
    }

    function installationSummary() {
        var parts = []
        if (root.cfg.installDisk) parts.push(qsTr("Install on %1").arg(root.cfg.installDisk))
        if (root.cfg.persistDisk) parts.push(qsTr("data on %1").arg(root.cfg.persistDisk))
        if (root.cfg.nukeDisks) parts.push(qsTr("wipe %1").arg(root.cfg.nukeDisks))
        if (root.cfg.softSerial) parts.push(qsTr("serial %1").arg(root.cfg.softSerial))
        if (root.cfg.console === "serial") parts.push(qsTr("serial console"))
        if (root.cfg.console === "vga") parts.push(qsTr("screen console"))
        if (root.cfg.rebootAfterInstall) parts.push(qsTr("reboot when done"))
        return parts.length > 0 ? parts.join(" · ") : qsTr("Installer defaults")
    }

    // ── Shared pieces ─────────────────────────────────────────────────────────

    // Move management and remove actions below the fields in a narrow panel.
    component PortControls: GridLayout {
        readonly property bool compact: width < Style.scaled(480)
        Layout.fillWidth: true
        columns: 4
        columnSpacing: Style.spacingSmallPlus
        rowSpacing: Style.spacingSmall
    }

    component Field: ColumnLayout {
        id: fieldRoot
        property string label: ""
        property string hint: ""
        default property alias control: slot.data
        Layout.fillWidth: true
        // Fields that share a row get equal widths (a row shares its width by
        // preferred width); a field can set another value to take more or less
        Layout.preferredWidth: 100
        spacing: Style.scaled(6)

        Text {
            text: fieldRoot.label
            visible: text.length > 0
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeDescription
            font.weight: Style.fontWeightMedium
            color: fieldRoot.enabled ? Style.text : Style.disabledText
            Layout.fillWidth: true
            elide: Text.ElideRight
        }
        ColumnLayout {
            id: slot
            Layout.fillWidth: true
            spacing: 0
        }
        Text {
            text: fieldRoot.hint
            visible: text.length > 0
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeCaption
            color: Style.muted
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    component CardTitle: RowLayout {
        id: cardTitle
        property alias text: titleLabel.text
        property string hint: ""
        Layout.fillWidth: true
        spacing: Style.spacingSmall
        Text {
            id: titleLabel
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeFormLabel
            font.weight: Style.fontWeightSemiBold
            color: Style.text
            Accessible.role: Accessible.Heading
            Accessible.name: text
        }
        Text {
            text: cardTitle.hint
            Layout.fillWidth: true
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeDescription
            color: Style.muted
            elide: Text.ElideRight
        }
    }

    component ControllerField: ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.spacingSmallPlus
        ImComboBox {
            Layout.fillWidth: true
            model: root.controllers.concat([qsTr("Custom controller")])
            currentIndex: root.customController ? root.controllers.length : root.controllers.indexOf(root.cfg.controllerUrl)
            displayText: currentIndex < 0 ? qsTr("Select controller") : currentText
            Accessible.name: qsTr("Controller")
            onActivated: function(index) {
                root.wizardContainer.eveControllerChoice = index
                root.setCfg("controllerUrl", root.customController
                            ? root.wizardContainer.eveCustomController : root.controllers[index])
            }
        }
        Field {
            visible: root.customController
            label: qsTr("Controller address")
            ImTextField {
                Layout.fillWidth: true
                placeholderText: "controller.example.com"
                objectName: "controller.address"
                Accessible.name: qsTr("Controller address")
                inputMethodHints: Qt.ImhNoPredictiveText
                text: root.wizardContainer.eveCustomController
                onTextEdited: {
                    root.wizardContainer.eveCustomController = text
                    root.setCfg("controllerUrl", text)
                }
            }
        }
    }

    component WifiFields: RowLayout {
        Layout.fillWidth: true
        spacing: Style.spacingMedium
        Field {
            label: qsTr("Network name")
            ImTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("SSID")
                inputMethodHints: Qt.ImhNoPredictiveText
                objectName: "wifi.ssid"
                Accessible.name: qsTr("WiFi network name")
                text: root.cfg.wifiSsid
                onTextChanged: if (text !== root.cfg.wifiSsid) root.setCfg("wifiSsid", text)
            }
        }
        Field {
            label: qsTr("Password")
            ImTextField {
                Layout.fillWidth: true
                placeholderText: qsTr("WPA2 passphrase")
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhSensitiveData
                Accessible.name: qsTr("WiFi password")
                text: root.cfg.wifiPassword
                onTextChanged: if (text !== root.cfg.wifiPassword) root.setCfg("wifiPassword", text)
            }
        }
    }

    // The proxy on/off line used by both views
    component ProxySwitchRow: RowLayout {
        id: proxySwitchRow
        property bool large: false
        Layout.fillWidth: true
        spacing: Style.spacingSmallPlus
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacingXXSmall
            Text {
                text: proxySwitchRow.large ? qsTr("My network uses a proxy") : qsTr("Use a proxy")
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeFormLabel
                font.weight: proxySwitchRow.large ? Style.fontWeightSemiBold : Font.Normal
                color: Style.text
                Layout.fillWidth: true
            }
            Text {
                visible: proxySwitchRow.large
                text: qsTr("Turn on if devices at this site reach the internet through a proxy server.")
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
                color: Style.muted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
        ImSwitch {
            accessibleName: qsTr("My network uses a proxy")
            checked: root.cfg.proxyEnabled
            onToggled: root.setCfg("proxyEnabled", checked)
        }
    }

    component ProxyAddressField: Field {
        label: qsTr("Proxy address")
        hint: qsTr("Host name and port of the proxy.")
        ImTextField {
            Layout.fillWidth: true
            placeholderText: qsTr("e.g. proxy.example.com:3128")
            font.family: Style.fontFamilyMono
            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUrlCharactersOnly
            objectName: "proxy.address"
            Accessible.name: qsTr("Proxy address")
            echoMode: text.includes("@") ? TextInput.Password : TextInput.Normal
            text: root.cfg.proxyAddress
            onTextChanged: if (text !== root.cfg.proxyAddress) root.setCfg("proxyAddress", text)
        }
    }

    // "The proxy inspects encrypted traffic" and its certificates
    // Inspection of encrypted traffic is its own setting: a proxy can do it,
    // but so can a firewall that the device is never told about.
    component InspectionSwitchRow: RowLayout {
        id: inspectionSwitchRow
        property bool large: false
        Layout.fillWidth: true
        spacing: Style.spacingSmallPlus
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.spacingXXSmall
            Text {
                text: inspectionSwitchRow.large ? qsTr("My network inspects encrypted traffic")
                                                : qsTr("Encrypted traffic is inspected")
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeFormLabel
                font.weight: inspectionSwitchRow.large ? Style.fontWeightSemiBold : Font.Normal
                color: Style.text
                Layout.fillWidth: true
            }
            Text {
                text: qsTr("Also called TLS or SSL inspection: a firewall or proxy opens secure (HTTPS) traffic to check it. Your network team knows whether this is done.")
                font.family: Style.fontFamily
                font.pointSize: Style.fontSizeDescription
                color: Style.muted
                wrapMode: Text.WordWrap
                Layout.fillWidth: true
            }
        }
        ImSwitch {
            accessibleName: qsTr("My network inspects encrypted traffic")
            checked: root.cfg.proxyInspects
            onToggled: root.setCfg("proxyInspects", checked)
        }
    }

    component InspectionCertificates: ColumnLayout {
        id: inspectionCerts
        property bool allowSeveral: false
        Layout.fillWidth: true
        spacing: Style.spacingSmall
        visible: root.cfg.proxyInspects

        Text {
            text: qsTr("The device has to trust the certificate of whatever inspects the traffic, or it cannot reach the controller. Ask your network team for the inspection CA certificate (a .pem or .crt file).")
            font.family: Style.fontFamily
            font.pointSize: Style.fontSizeDescription
            color: Style.muted
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }

        Repeater {
            model: root.cfg.proxyInspects ? root.cfg.proxyCertPaths : []
            ImFileRow {
                id: certRow
                required property string modelData
                required property int index
                readonly property var info: root.certDetail(modelData)
                Layout.fillWidth: true
                label: index === 0 ? qsTr("Inspection CA certificate") : ""
                path: modelData
                detail: info.text
                detailKind: info.kind
                onCleared: {
                    var list = root.cfg.proxyCertPaths.slice()
                    list.splice(certRow.index, 1)
                    root.setCfg("proxyCertPaths", list)
                }
            }
        }

        ImFileRow {
            objectName: "proxy.inspection"
            id: addCertRow
            visible: root.cfg.proxyCertPaths.length === 0 || inspectionCerts.allowSeveral
            Layout.fillWidth: true
            label: root.cfg.proxyCertPaths.length === 0 ? qsTr("Inspection CA certificate") : qsTr("Another certificate")
            onChooseRequested: root.pickFile(qsTr("Choose the inspection CA certificate"), root.certFilter, function(path) {
                var list = root.cfg.proxyCertPaths.slice()
                if (list.indexOf(path) < 0)
                    list.push(path)
                root.setCfg("proxyCertPaths", list)
            })
        }
    }

    // ── Content ───────────────────────────────────────────────────────────────

    content: [
        ColumnLayout {
            anchors.fill: parent
            spacing: Style.spacingSmall
            ImBanner {
                Layout.fillWidth: true
                visible: root.configError.length > 0
                kind: "err"
                text: root.configError
                textFormat: Text.PlainText
                Accessible.role: Accessible.AlertMessage
            }
            ImBanner {
                Layout.fillWidth: true
                visible: root.wizardContainer.targetDisks.length > 0
                kind: "warn"
                textFormat: Text.PlainText
                text: qsTr("The installer will erase %1 on the target device when it boots.").arg(root.wizardContainer.targetDisks)
            }
            Flickable {
                id: formFlickable
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentWidth: width
                contentHeight: formColumn.implicitHeight + Style.spacingSmall
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ImScrollBar { policy: ScrollBar.AsNeeded }

                ColumnLayout {
                    id: formColumn
                    // Leave room for the scroll bar when there is one
                    width: parent.width - (formFlickable.contentHeight > formFlickable.height ? Style.scrollBarWidth + Style.spacingXSmall : 0)
                    spacing: Style.spacingSmallPlus

                    ImSegmented {
                        accessibleName: qsTr("Level of detail")
                        options: [ { value: "simple", label: qsTr("Simple") }, { value: "advanced", label: qsTr("Advanced") } ]
                        value: root.advanced ? "advanced" : "simple"
                        onSelected: function(value) {
                            root.revealAdvanced = false
                            root.wizardContainer.setEveConfigMode(value)
                        }
                    }

                    Loader {
                        id: fields
                        Layout.fillWidth: true
                        sourceComponent: root.advanced ? advancedView : simpleView
                    }

                    Item { implicitHeight: Style.spacingXSmall }
                }
            }
        }
    ]

    // ── Simple ────────────────────────────────────────────────────────────────

    Component {
        id: simpleView

        ColumnLayout {
            spacing: Style.spacingSmallPlus

            // Settings from Advanced that this view does not show
            ImBanner {
                readonly property var names: root.wizardContainer.eveAdvancedSettings()
                Layout.fillWidth: true
                visible: names.length > 0
                kind: "neutral"
                textFormat: Text.StyledText
                text: (names.length === 1 ? qsTr("<b>1 advanced setting is active</b> (%1). It stays in effect.").arg(names[0])
                                          : qsTr("<b>%1 advanced settings are active</b> (%2). They stay in effect.").arg(names.length).arg(names.join(", ")))
                      + " <a href=\"advanced\">" + qsTr("Show in Advanced") + "</a>"
                onLinkActivated: root.wizardContainer.setEveConfigMode("advanced")
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.border
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.spacingSmall
                CardTitle { text: qsTr("Controller") }
                ControllerField {}
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.border
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.spacingSmall
                enabled: !root.bootstrapActive
                opacity: enabled ? 1.0 : 0.55
                CardTitle { text: qsTr("Wi-Fi"); hint: qsTr("Leave empty to use a network cable") }
                WifiFields {}
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.border
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.spacingSmallPlus
                enabled: !root.bootstrapActive
                opacity: enabled ? 1.0 : 0.55
                ProxySwitchRow { large: true }
                ProxyAddressField { visible: root.cfg.proxyEnabled && root.proxyMethod === "address" }
                // Set up another way in Advanced: say so instead of asking for an address
                Text {
                    visible: root.cfg.proxyEnabled && root.proxyMethod !== "address"
                    text: (root.proxyMethod === "wpad" ? qsTr("The device finds the proxy by automatic discovery (WPAD).")
                                                       : qsTr("The device finds the proxy through a PAC script."))
                          + " <a href=\"advanced\">" + qsTr("Change in Advanced") + "</a>"
                    textFormat: Text.StyledText
                    linkColor: Style.accentText
                    onLinkActivated: root.wizardContainer.setEveConfigMode("advanced")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    color: Style.muted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                    HoverHandler { cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 1
                color: Style.border
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: Style.spacingSmallPlus
                enabled: !root.bootstrapActive
                opacity: enabled ? 1.0 : 0.55
                InspectionSwitchRow { large: true }
                InspectionCertificates {}
            }
        }
    }

    // ── Advanced ──────────────────────────────────────────────────────────────

    Component {
        id: advancedView

        ColumnLayout {
            spacing: Style.scaled(3)

            ImSection {
                objectName: "controller"
                Layout.fillWidth: true
                title: qsTr("Controller")
                summary: root.cfg.controllerUrl || (root.customController ? qsTr("Custom controller") : "")
                badge: root.badge(root.countSet([root.cfg.rootCertPath, root.cfg.onboardCertPath]))

                ControllerField {}
                ImFileRow {
                    readonly property var info: root.certDetail(root.cfg.rootCertPath)
                    Layout.fillWidth: true
                    label: qsTr("Controller root certificate")
                    emptyText: qsTr("Not needed for ZEDEDA cloud")
                    objectName: "controller.rootCert"
                    path: root.cfg.rootCertPath
                    detail: path.length > 0 ? info.text
                          : qsTr("Leave empty for zedcloud.zededa.net and the other ZEDEDA clusters. Only a controller you host yourself, with a certificate from your own certificate authority, needs this.")
                    detailKind: path.length > 0 ? info.kind : ""
                    onChooseRequested: root.pickFile(qsTr("Choose the controller root certificate"), root.certFilter,
                                                     function(path) { root.setCfg("rootCertPath", path) })
                    onCleared: root.setCfg("rootCertPath", "")
                }
                ImFileRow {
                    readonly property var info: root.certDetail(root.cfg.onboardCertPath)
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    label: qsTr("Onboarding certificate")
                    emptyText: qsTr("The one in the image")
                    objectName: "controller.onboardCert"
                    path: root.cfg.onboardCertPath
                    detail: path.length > 0 ? info.text
                          : qsTr("Leave empty unless your organisation has its own onboarding certificate. The one in the image works for any number of devices: the controller tells them apart by their serial number.")
                    detailKind: path.length > 0 ? info.kind : ""
                    onChooseRequested: root.pickFile(qsTr("Choose the onboarding certificate"), root.certFilter,
                                                     function(path) { root.setCfg("onboardCertPath", path) })
                    onCleared: root.setCfg("onboardCertPath", "")
                }
                ImFileRow {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    label: qsTr("Onboarding key")
                    emptyText: qsTr("The one in the image")
                    objectName: "controller.onboardKey"
                    path: root.cfg.onboardKeyPath
                    detail: qsTr("The key that belongs to the onboarding certificate: choose both, or neither.")
                    onChooseRequested: root.pickFile(qsTr("Choose the onboarding key"),
                                                     qsTr("Keys (*.pem *.key);;All files (*)"),
                                                     function(path) { root.setCfg("onboardKeyPath", path) })
                    onCleared: root.setCfg("onboardKeyPath", "")
                }
            }

            ImSection {
                objectName: "network"
                Layout.fillWidth: true
                enabled: !root.bootstrapActive
                title: qsTr("Network interfaces")
                summary: root.bootstrapActive ? qsTr("From the bootstrap config") : root.interfacesSummary()
                badge: root.bootstrapActive ? "" : root.badge(ifaceModel.count)

                Text {
                    visible: ifaceModel.count === 0
                    text: qsTr("No interface is listed, so EVE-OS uses its default: DHCP on the wired ports. Add one to set a static address, NTP servers or VLANs.")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    color: Style.muted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: ifaceModel.count > 0
                    text: qsTr("EVE-OS reaches the controller through the ports marked Management.")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    color: Style.muted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }

                Repeater {
                    model: ifaceModel

                    Rectangle {
                        id: ifaceCard
                        required property int index
                        required property string ifName
                        required property string mode
                        required property bool isMgmt
                        required property string ip
                        required property string gateway
                        required property string dns
                        required property string ntp
                        required property var vlans

                        Layout.fillWidth: true
                        implicitHeight: ifaceColumn.implicitHeight + Style.spacingSmallPlus * 2
                        radius: Style.sidebarItemBorderRadius
                        color: Style.bg
                        border.width: 1
                        border.color: Style.border

                        ColumnLayout {
                            id: ifaceColumn
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: Style.spacingSmallPlus
                            spacing: Style.spacingSmall

                            PortControls {
                                id: ifaceControls
                                Field {
                                    label: qsTr("Interface")
                                    Layout.fillWidth: ifaceControls.compact
                                    Layout.columnSpan: ifaceControls.compact ? 2 : 1
                                    Layout.preferredWidth: Style.scaled(110)
                                    ImTextField {
                                        Layout.fillWidth: true
                                        font.family: Style.fontFamilyMono
                                        placeholderText: "eth0"
                                        inputMethodHints: Qt.ImhNoPredictiveText
                                        objectName: "network." + ifaceCard.index + ".name"
                                        Accessible.name: qsTr("Interface name")
                                        text: ifaceCard.ifName
                                        onTextChanged: root.setIface(ifaceCard.index, "ifName", text)
                                    }
                                }
                                Field {
                                    label: qsTr("Addressing")
                                    Layout.fillWidth: ifaceControls.compact
                                    Layout.columnSpan: ifaceControls.compact ? 2 : 1
                                    Layout.preferredWidth: Style.scaled(130)
                                    ImComboBox {
                                        Layout.fillWidth: true
                                        model: [qsTr("DHCP"), qsTr("Static")]
                                        currentIndex: ifaceCard.mode === "static" ? 1 : 0
                                        Accessible.name: qsTr("Addressing of %1").arg(ifaceCard.ifName)
                                        onActivated: function(i) { root.setIface(ifaceCard.index, "mode", i === 1 ? "static" : "dhcp") }
                                    }
                                }
                                ImSwitch {
                                    Layout.fillWidth: true
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.columnSpan: ifaceControls.compact ? 3 : 1
                                    text: qsTr("Management")
                                    objectName: "network." + ifaceCard.index + ".management"
                                    accessibleName: qsTr("Management for %1").arg(ifaceCard.ifName)
                                    checked: ifaceCard.isMgmt
                                    onToggled: root.setIface(ifaceCard.index, "isMgmt", checked)
                                }
                                ImIconButton {
                                    Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                                    implicitWidth: Style.scaled(40)
                                    implicitHeight: Style.scaled(40)
                                    iconName: "trash"
                                    label: qsTr("Remove %1").arg(ifaceCard.ifName)
                                    onClicked: {
                                        ifaceModel.remove(ifaceCard.index)
                                        root.syncInterfaces()
                                    }
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: Style.spacingSmallPlus
                                visible: ifaceCard.mode === "static"

                                Field {
                                    label: qsTr("IP address / prefix")
                                    ImTextField {
                                        Layout.fillWidth: true
                                        font.family: Style.fontFamilyMono
                                        placeholderText: "192.168.1.100/24"
                                        objectName: "network." + ifaceCard.index + ".ip"
                                        Accessible.name: qsTr("IP address of %1").arg(ifaceCard.ifName)
                                        text: ifaceCard.ip
                                        onTextChanged: root.setIface(ifaceCard.index, "ip", text)
                                    }
                                }
                                Field {
                                    label: qsTr("Gateway")
                                    ImTextField {
                                        Layout.fillWidth: true
                                        font.family: Style.fontFamilyMono
                                        placeholderText: "192.168.1.1"
                                        objectName: "network." + ifaceCard.index + ".gateway"
                                        Accessible.name: qsTr("Gateway of %1").arg(ifaceCard.ifName)
                                        text: ifaceCard.gateway
                                        onTextChanged: root.setIface(ifaceCard.index, "gateway", text)
                                    }
                                }
                                Field {
                                    label: qsTr("DNS servers")
                                    ImTextField {
                                        Layout.fillWidth: true
                                        font.family: Style.fontFamilyMono
                                        placeholderText: "192.168.1.1, 8.8.8.8"
                                        objectName: "network." + ifaceCard.index + ".dns"
                                        Accessible.name: qsTr("DNS servers of %1").arg(ifaceCard.ifName)
                                        text: ifaceCard.dns
                                        onTextChanged: root.setIface(ifaceCard.index, "dns", text)
                                    }
                                }
                            }

                            Field {
                                label: qsTr("NTP servers")
                                hint: qsTr("Comma-separated. Empty: the servers from DHCP, or the EVE-OS default.")
                                ImTextField {
                                    Layout.fillWidth: true
                                    placeholderText: qsTr("e.g. 0.pool.ntp.org, 192.168.1.5")
                                    inputMethodHints: Qt.ImhNoPredictiveText
                                    objectName: "network." + ifaceCard.index + ".ntp"
                                    Accessible.name: qsTr("NTP servers of %1").arg(ifaceCard.ifName)
                                    text: ifaceCard.ntp
                                    onTextChanged: root.setIface(ifaceCard.index, "ntp", text)
                                }
                            }

                            Repeater {
                                model: ifaceCard.vlans

                                ColumnLayout {
                                    id: vlanRow
                                    required property int index
                                    required property string tag
                                    required property string mode
                                    required property bool isMgmt
                                    required property string ip
                                    required property string gateway
                                    required property string dns
                                    Layout.fillWidth: true
                                    spacing: Style.spacingSmall

                                    PortControls {
                                        id: vlanControls
                                        Field {
                                            label: qsTr("VLAN tag")
                                            Layout.fillWidth: vlanControls.compact
                                            Layout.columnSpan: vlanControls.compact ? 2 : 1
                                            Layout.preferredWidth: Style.scaled(110)
                                            ImTextField {
                                                Layout.fillWidth: true
                                                font.family: Style.fontFamilyMono
                                                placeholderText: "1–4094"
                                                inputMethodHints: Qt.ImhDigitsOnly
                                                objectName: "network." + ifaceCard.index + ".vlan." + vlanRow.index + ".tag"
                                                Accessible.name: qsTr("VLAN tag on %1").arg(ifaceCard.ifName)
                                                text: vlanRow.tag
                                                onTextChanged: root.setVlan(ifaceCard.index, vlanRow.index, "tag", text)
                                            }
                                        }
                                        Field {
                                            label: qsTr("Addressing")
                                            Layout.fillWidth: vlanControls.compact
                                            Layout.columnSpan: vlanControls.compact ? 2 : 1
                                            Layout.preferredWidth: Style.scaled(130)
                                            ImComboBox {
                                                Layout.fillWidth: true
                                                model: [qsTr("DHCP"), qsTr("Static")]
                                                currentIndex: vlanRow.mode === "static" ? 1 : 0
                                                Accessible.name: qsTr("Addressing of VLAN %1").arg(vlanRow.tag)
                                                onActivated: function(i) { root.setVlan(ifaceCard.index, vlanRow.index, "mode", i === 1 ? "static" : "dhcp") }
                                            }
                                        }
                                        ImSwitch {
                                            Layout.fillWidth: true
                                            Layout.alignment: Qt.AlignBottom
                                            Layout.columnSpan: vlanControls.compact ? 3 : 1
                                            text: qsTr("Management")
                                            accessibleName: qsTr("Management for VLAN %1").arg(vlanRow.tag)
                                            checked: vlanRow.isMgmt
                                            onToggled: root.setVlan(ifaceCard.index, vlanRow.index, "isMgmt", checked)
                                        }
                                        ImIconButton {
                                            Layout.alignment: Qt.AlignRight | Qt.AlignBottom
                                            implicitWidth: Style.scaled(40)
                                            implicitHeight: Style.scaled(40)
                                            iconName: "trash"
                                            label: qsTr("Remove VLAN %1").arg(vlanRow.tag)
                                            onClicked: {
                                                ifaceModel.get(ifaceCard.index).vlans.remove(vlanRow.index)
                                                root.syncInterfaces()
                                            }
                                        }
                                    }
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: Style.spacingSmallPlus
                                        visible: vlanRow.mode === "static"
                                        Field {
                                            label: qsTr("IP address / prefix")
                                            ImTextField {
                                                Layout.fillWidth: true
                                                font.family: Style.fontFamilyMono
                                                placeholderText: "10.1.20.5/24"
                                                objectName: "network." + ifaceCard.index + ".vlan." + vlanRow.index + ".ip"
                                                Accessible.name: qsTr("IP address of VLAN %1").arg(vlanRow.tag)
                                                text: vlanRow.ip
                                                onTextChanged: root.setVlan(ifaceCard.index, vlanRow.index, "ip", text)
                                            }
                                        }
                                        Field {
                                            label: qsTr("Gateway")
                                            ImTextField {
                                                Layout.fillWidth: true
                                                font.family: Style.fontFamilyMono
                                                placeholderText: "10.1.20.1"
                                                objectName: "network." + ifaceCard.index + ".vlan." + vlanRow.index + ".gateway"
                                                Accessible.name: qsTr("Gateway of VLAN %1").arg(vlanRow.tag)
                                                text: vlanRow.gateway
                                                onTextChanged: root.setVlan(ifaceCard.index, vlanRow.index, "gateway", text)
                                            }
                                        }
                                        Field {
                                            label: qsTr("DNS servers")
                                            ImTextField {
                                                Layout.fillWidth: true
                                                font.family: Style.fontFamilyMono
                                                placeholderText: "10.1.20.1"
                                                objectName: "network." + ifaceCard.index + ".vlan." + vlanRow.index + ".dns"
                                                Accessible.name: qsTr("DNS servers of VLAN %1").arg(vlanRow.tag)
                                                text: vlanRow.dns
                                                onTextChanged: root.setVlan(ifaceCard.index, vlanRow.index, "dns", text)
                                            }
                                        }
                                    }
                                }
                            }

                            ImButton {
                                text: qsTr("Add VLAN")
                                accessibleDescription: qsTr("Add a VLAN on %1").arg(ifaceCard.ifName)
                                onClicked: {
                                    ifaceModel.get(ifaceCard.index).vlans.append({ tag: "", mode: "dhcp", isMgmt: false, ip: "", gateway: "", dns: "" })
                                    root.syncInterfaces()
                                }
                            }
                        }
                    }
                }

                ImButton {
                    text: qsTr("Add interface")
                    onClicked: root.addInterface()
                }
            }

            ImSection {
                objectName: "wifi"
                Layout.fillWidth: true
                enabled: !root.bootstrapActive
                title: qsTr("Wi-Fi")
                summary: root.bootstrapActive ? qsTr("From the bootstrap config") : (root.cfg.wifiSsid || qsTr("Not set"))
                badge: root.bootstrapActive ? "" : root.badge(root.cfg.wifiSsid ? 1 : 0)

                Text {
                    text: qsTr("A WiFi network for EVE-OS to use on first boot. Leave empty to use a network cable.")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    color: Style.muted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                WifiFields {}
            }

            ImSection {
                objectName: "proxy"
                Layout.fillWidth: true
                enabled: !root.bootstrapActive
                title: qsTr("Proxy and traffic inspection")
                summary: root.bootstrapActive ? qsTr("From the bootstrap config") : root.proxySummary()
                badge: root.bootstrapActive ? ""
                       : root.badge(root.countSet([root.cfg.proxyEnabled,
                                                   root.cfg.proxyEnabled && root.proxyMethod === "address" && root.cfg.proxyExceptions,
                                                   root.cfg.proxyInspects && root.cfg.proxyCertPaths.length > 0]))

                ProxySwitchRow {}

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Style.spacingSmallPlus
                    visible: root.cfg.proxyEnabled

                    // One way of finding the proxy: EVE-OS uses a PAC script
                    // whenever it has one, so the ways are not combined
                    Field {
                        label: qsTr("The device finds the proxy by")
                        hint: root.proxyMethod === "wpad"
                              ? qsTr("The device asks the network where the proxy is (WPAD, through DHCP and DNS). Nothing to fill in; the network has to offer it.")
                            : root.proxyMethod === "pacUrl"
                              ? qsTr("The device downloads a PAC script, which names the proxy for each destination.")
                            : root.proxyMethod === "pacFile"
                              ? qsTr("The PAC script is put on the device, so nothing has to be downloaded.")
                              : qsTr("The usual way: your network team gives you a host name and port.")
                        ImComboBox {
                            id: proxyMethodCombo
                            Layout.fillWidth: true
                            readonly property var methods: ["address", "wpad", "pacUrl", "pacFile"]
                            model: [qsTr("Its address"), qsTr("Automatic discovery (WPAD)"),
                                    qsTr("A PAC script at a URL"), qsTr("A PAC script from a file")]
                            currentIndex: Math.max(0, methods.indexOf(root.proxyMethod))
                            Accessible.name: qsTr("How the device finds the proxy")
                            onActivated: function(i) { root.setCfg("proxyMethod", methods[i]) }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Style.spacingMedium
                        visible: root.proxyMethod === "address"
                        ProxyAddressField {
                            Layout.alignment: Qt.AlignTop
                            Layout.preferredWidth: 150
                        }
                        Field {
                            Layout.alignment: Qt.AlignTop
                            label: qsTr("Do not proxy")
                            hint: qsTr("Comma-separated hosts, domains or networks.")
                            ImTextField {
                                Layout.fillWidth: true
                                font.family: Style.fontFamilyMono
                                placeholderText: qsTr("e.g. .corp.example.com")
                                inputMethodHints: Qt.ImhNoPredictiveText
                                Accessible.name: qsTr("Do not proxy")
                                text: root.cfg.proxyExceptions
                                onTextChanged: if (text !== root.cfg.proxyExceptions) root.setCfg("proxyExceptions", text)
                            }
                        }
                    }
                    Field {
                        visible: root.proxyMethod === "pacUrl"
                        label: qsTr("PAC script URL")
                        ImTextField {
                            Layout.fillWidth: true
                            placeholderText: qsTr("e.g. http://wpad.example.com/proxy.pac")
                            inputMethodHints: Qt.ImhNoPredictiveText | Qt.ImhUrlCharactersOnly
                            objectName: "proxy.pacUrl"
                            Accessible.name: qsTr("PAC script URL")
                            text: root.cfg.proxyPacUrl
                            onTextChanged: if (text !== root.cfg.proxyPacUrl) root.setCfg("proxyPacUrl", text)
                        }
                    }
                    ImFileRow {
                        visible: root.proxyMethod === "pacFile"
                        Layout.fillWidth: true
                        label: qsTr("PAC file")
                        objectName: "proxy.pacFile"
                        path: root.cfg.proxyPacFilePath
                        onChooseRequested: root.pickFile(qsTr("Choose the PAC file"), qsTr("PAC files (*.pac *.dat *.js);;All files (*)"),
                                                         function(path) { root.setCfg("proxyPacFilePath", path) })
                        onCleared: root.setCfg("proxyPacFilePath", "")
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: Style.border
                }

                InspectionSwitchRow {}
                InspectionCertificates { allowSeveral: true }
            }

            ImSection {
                objectName: "install"
                Layout.fillWidth: true
                title: qsTr("Installation")
                enabled: !root.isIso
                summary: root.isIso ? qsTr("Only for raw images") : root.installationSummary()
                badge: root.isIso ? "" : root.badge(root.countSet([root.cfg.installDisk, root.cfg.persistDisk, root.cfg.nukeDisks,
                                                                   root.cfg.softSerial, root.cfg.console, root.cfg.rebootAfterInstall]))
                onEnabledChanged: if (!enabled) expanded = false

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.spacingMedium
                    Field {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Install EVE-OS on")
                        hint: root.cfg.hardware === "fr201-nvme"
                              ? qsTr("Linux disk name. Empty: sdb, the NVMe drive of an OnLogic FR201 without eMMC.")
                              : qsTr("Linux disk name, e.g. nvme0n1. Empty: the first free disk.")
                        ImTextField {
                            Layout.fillWidth: true
                            font.family: Style.fontFamilyMono
                            placeholderText: root.cfg.hardware === "fr201-nvme" ? "sdb" : qsTr("Chosen by the installer")
                            inputMethodHints: Qt.ImhNoPredictiveText
                            objectName: "install.disk"
                            Accessible.name: qsTr("Install disk")
                            text: root.cfg.installDisk
                            onTextChanged: if (text !== root.cfg.installDisk) root.setCfg("installDisk", text)
                        }
                    }
                    Field {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Store data (/persist) on")
                        hint: qsTr("One disk, or several separated by commas.")
                        ImTextField {
                            Layout.fillWidth: true
                            font.family: Style.fontFamilyMono
                            placeholderText: qsTr("Same disk as EVE-OS")
                            inputMethodHints: Qt.ImhNoPredictiveText
                            objectName: "install.persist"
                            Accessible.name: qsTr("Persist disk")
                            text: root.cfg.persistDisk
                            onTextChanged: if (text !== root.cfg.persistDisk) root.setCfg("persistDisk", text)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Style.spacingMedium
                    Field {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Wipe these disks first")
                        hint: qsTr("Clears their partition tables before installing, e.g. sda, sdb.")
                        ImTextField {
                            Layout.fillWidth: true
                            font.family: Style.fontFamilyMono
                            placeholderText: qsTr("None")
                            inputMethodHints: Qt.ImhNoPredictiveText
                            objectName: "install.wipe"
                            Accessible.name: qsTr("Disks to wipe")
                            text: root.cfg.nukeDisks
                            onTextChanged: if (text !== root.cfg.nukeDisks) root.setCfg("nukeDisks", text)
                        }
                    }
                    Field {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Soft serial number")
                        hint: qsTr("Identifies the device at onboarding in place of the hardware serial.")
                        ImTextField {
                            Layout.fillWidth: true
                            font.family: Style.fontFamilyMono
                            placeholderText: qsTr("Generated by the installer")
                            inputMethodHints: Qt.ImhNoPredictiveText
                            objectName: "install.serial"
                            Accessible.name: qsTr("Soft serial number")
                            text: root.cfg.softSerial
                            onTextChanged: if (text !== root.cfg.softSerial) root.setCfg("softSerial", text)
                        }
                    }
                }

                Field {
                    label: qsTr("Console")
                    enabled: root.consoleChoice !== "no"
                    hint: root.consoleChoice === "no"
                          ? qsTr("EVE-OS chooses the console for this ARM board itself.")
                        : root.consoleChoice === "maybe"
                          ? qsTr("ttyS0 is right for PCs and the OnLogic FR201. For other ARM boards, leave this on Image default.")
                          : qsTr("The serial port is ttyS0 at 115200 baud.")
                    ImComboBox {
                        Layout.fillWidth: true
                        model: [qsTr("Image default"), qsTr("Screen"), qsTr("Serial port (ttyS0)")]
                        currentIndex: root.cfg.console === "vga" ? 1 : root.cfg.console === "serial" ? 2 : 0
                        Accessible.name: qsTr("Console")
                        onActivated: function(i) { root.setCfg("console", i === 1 ? "vga" : i === 2 ? "serial" : "") }
                    }
                }
                ImSwitch {
                    Layout.fillWidth: true
                    text: qsTr("Reboot automatically after installation")
                    checked: root.cfg.rebootAfterInstall
                    onToggled: root.setCfg("rebootAfterInstall", checked)
                }
            }

            ImSection {
                objectName: "access"
                Layout.fillWidth: true
                title: qsTr("Device access")
                summary: root.cfg.authorizedKeys ? qsTr("SSH key set") : qsTr("Not set")
                badge: root.badge(root.cfg.authorizedKeys ? 1 : 0)

                Field {
                    label: qsTr("SSH public key for the debug console")
                    hint: qsTr("Used only until the controller takes over the device configuration.")
                    ImTextField {
                        Layout.fillWidth: true
                        font.family: Style.fontFamilyMono
                        placeholderText: "ssh-ed25519 AAAA… name@host"
                        inputMethodHints: Qt.ImhNoPredictiveText
                        objectName: "access.ssh"
                        Accessible.name: qsTr("SSH public key")
                        text: root.cfg.authorizedKeys
                        onTextChanged: if (text !== root.cfg.authorizedKeys) root.setCfg("authorizedKeys", text)
                    }
                }
            }

            ImSection {
                objectName: "bootstrap"
                Layout.fillWidth: true
                title: qsTr("Bootstrap config")
                summary: root.bootstrapActive ? root.cfg.bootstrapConfigPath.split(/[\\/]/).pop() : qsTr("Not set")
                badge: root.badge(root.bootstrapActive ? 1 : 0)

                Text {
                    text: qsTr("A bootstrap config is a file exported from the controller for one device. When one is chosen, the network settings come from that file, and the Network interfaces, WiFi and Proxy sections are switched off.")
                    font.family: Style.fontFamily
                    font.pointSize: Style.fontSizeDescription
                    color: Style.muted
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                ImFileRow {
                    Layout.fillWidth: true
                    label: qsTr("Bootstrap config file (bootstrap-config.pb)")
                    objectName: "bootstrap.file"
                    path: root.cfg.bootstrapConfigPath
                    onChooseRequested: root.pickFile(qsTr("Choose the bootstrap config"),
                                                     qsTr("Bootstrap config (*.pb);;All files (*)"),
                                                     function(path) { root.setCfg("bootstrapConfigPath", path) })
                    onCleared: root.setCfg("bootstrapConfigPath", "")
                }
            }
        }
    }

    // Used where the system's own file chooser is not available
    ImFileDialog {
        id: fallbackDialog
        property var picked: null
        parent: Overlay.overlay
        anchors.centerIn: parent
        onAccepted: {
            if (picked)
                picked(root.imageWriter.localFilePath(selectedFile))
            picked = null
        }
    }

    Component.onCompleted: {
        // A downloaded release goes to the production cluster unless told
        // otherwise; a local image file keeps the controller it was built for.
        if (root.wizardContainer.eveControllerChoice < 0) {
            var wanted = root.wizardContainer.useLocalImage ? "" : root.controllers[0]
            if (root.cfg.controllerUrl !== wanted)
                root.setCfg("controllerUrl", wanted)
        }
        // A console chosen for another image does not carry over to a board it is wrong for
        if (root.consoleChoice === "no" && root.cfg.console.length > 0)
            root.setCfg("console", "")
        root.loadInterfaces()
        if (root.wizardContainer.editInstallation) {
            root.wizardContainer.editInstallation = false
            root.revealField("install.wipe")
        }
    }
}
