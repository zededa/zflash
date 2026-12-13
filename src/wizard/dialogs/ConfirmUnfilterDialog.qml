// SPDX-License-Identifier: Apache-2.0
// Copyright (C) 2025 Raspberry Pi Ltd

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import RpiImager
import "../../qmlcomponents"

BaseDialog {
    id: root
    
    // Override positioning for overlayParent support
    closePolicy: Popup.CloseOnEscape
    required property Item overlayParent
    parent: overlayParent
    anchors.centerIn: parent
    width: Math.min(maxDialogWidth, Style.scaled(450))

    signal confirmed()
    signal cancelled()

    readonly property string riskText: CommonStrings.warningRiskText
    readonly property string proceedText: CommonStrings.warningProceedText
    readonly property string systemDriveText: CommonStrings.systemDriveText

    // Custom escape handling
    function escapePressed() {
        root.close()
        root.cancelled()
    }

    // Register focus groups when component is ready
    Component.onCompleted: {
        registerFocusGroup("warning", function(){ 
            // Only include warning text when screen reader is active (otherwise it's not focusable)
            return (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? [warningText] : []
        }, 0)
        registerFocusGroup("buttons", function(){ 
            return [keepFilterButton, showSystemButton] 
        }, 1)
    }

    Text {
        text: qsTr("Show system drives?")
        font.family: Style.fontFamily
        font.pointSize: Math.round(20 * Style.fontScale)
        font.weight: Style.fontWeightSemiBold
        color: Style.text
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        Accessible.role: Accessible.Heading
    }

    Text {
        id: warningText
        textFormat: Text.StyledText
        text: root.systemDriveText
              + "<br><br>" + root.riskText + "<br><br>" + root.proceedText
        font.pointSize: Style.fontSizeSm
        font.family: Style.fontFamily
        color: Style.textDescriptionColor
        wrapMode: Text.WordWrap
        Layout.fillWidth: true
        Accessible.role: Accessible.StaticText
        Accessible.name: text.replace(/<[^>]+>/g, '')  // Strip HTML tags for accessibility
        Accessible.ignored: false
        Accessible.focusable: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
        focusPolicy: (root.imageWriter && root.imageWriter.isScreenReaderActive()) ? Qt.TabFocus : Qt.NoFocus
        activeFocusOnTab: root.imageWriter ? root.imageWriter.isScreenReaderActive() : false
    }

    ImDialogActions {
        ImButton {
            id: keepFilterButton
            text: qsTr("Keep hidden")
            accessibleDescription: qsTr("Keep system drives hidden to prevent accidental damage to your operating system")
            onClicked: {
                root.close()
                root.cancelled()
            }
        }

        ImButtonRed {
            id: showSystemButton
            text: qsTr("Show system drives")
            destructive: true
            accessibleDescription: qsTr("Remove the safety filter and display system drives in the storage device list")
            onClicked: {
                root.close()
                root.confirmed()
            }
        }
    }
}
