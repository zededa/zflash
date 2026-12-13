// SPDX-License-Identifier: Apache-2.0

import QtQuick
import QtQuick.Layouts
import "../../qmlcomponents"
import RpiImager

RowLayout {
    Layout.fillWidth: true
    Layout.topMargin: Style.spacingXXSmall
    spacing: Style.spacingTiny

    ImIcon {
        name: "alert"
        color: message.color
        size: Style.scaled(15)
        Accessible.ignored: true
    }
    Text {
        id: message
        Layout.fillWidth: true
        text: qsTr("This file already exists. Saving will replace it.")
        font.family: Style.fontFamily
        font.pointSize: Style.fontSizeDescription
        font.weight: Style.fontWeightMedium
        color: Style.dark ? Qt.lighter(Style.warn, 1.27) : Style.warn
        wrapMode: Text.WordWrap
        Accessible.role: Accessible.AlertMessage
        Accessible.name: text
    }
}
