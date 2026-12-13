/*
 * SPDX-License-Identifier: Apache-2.0
 * Copyright (C) 2026 ZEDEDA, Inc.
 *
 * An on/off switch: a pill-shaped track with a round knob, accent when on.
 * Set accessibleName when the label is provided by a separate control.
 */

import QtQuick
import QtQuick.Templates as T

import RpiImager

T.Switch {
    id: control

    property string accessibleName: text

    spacing: Style.spacingSmallPlus
    rightPadding: text.length ? indicator.implicitWidth + spacing : 0
    implicitWidth: text.length ? implicitContentWidth + rightPadding : indicator.implicitWidth
    implicitHeight: text.length ? Math.max(Style.buttonHeightStandard, implicitContentHeight) : indicator.implicitHeight
    activeFocusOnTab: true
    focusPolicy: Qt.TabFocus
    hoverEnabled: true

    contentItem: Text {
        text: control.text
        font.family: Style.fontFamily
        font.pointSize: Style.fontSizeFormLabel
        font.weight: Style.fontWeightMedium
        color: control.enabled ? Style.formLabelColor : Style.disabledText
        verticalAlignment: Text.AlignVCenter
        wrapMode: Text.WordWrap
        Accessible.ignored: true
    }

    indicator: Rectangle {
        implicitWidth: Style.scaled(40)
        implicitHeight: Style.scaled(22)
        x: control.width - width
        y: (control.height - height) / 2
        radius: height / 2
        color: !control.enabled ? Style.surface2
             : control.checked ? Style.formControlActiveColor : Style.formControlBorderColor
        Behavior on color { ColorAnimation { duration: 120 } }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -Style.scaled(4)
            visible: control.visualFocus
            radius: height / 2
            color: "transparent"
            border.width: Style.scaled(2)
            border.color: Style.focusOutlineColor
        }

        Rectangle {
            width: Style.scaled(16)
            height: width
            radius: width / 2
            y: (parent.height - height) / 2
            x: control.checked ? parent.width - width - y : y
            color: "white"
            Behavior on x { NumberAnimation { duration: 120 } }
        }
    }

    Accessible.role: Accessible.CheckBox
    Accessible.name: control.accessibleName
    Accessible.checkable: true
    Accessible.checked: control.checked
    Accessible.onToggleAction: control.click()
    Accessible.onPressAction: control.click()

    Keys.onReturnPressed: event => { if (!event.isAutoRepeat) control.click() }
    Keys.onEnterPressed: event => { if (!event.isAutoRepeat) control.click() }
}
