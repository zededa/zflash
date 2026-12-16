// SPDX-License-Identifier: Apache-2.0

pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import RpiImager

Rectangle {
    id: card

    required property string downloadSize
    required property string driveSize
    required property string filename
    required property string releaseDate
    required property bool iso
    property bool compact: false

    readonly property int inset: compact ? Style.spacingMedium : Style.spacingLarge
    readonly property int sideInset: width < Style.scaled(320) ? Style.spacingMedium : Style.scaled(25)
    readonly property string imageFormat: {
        const name = filename.toLowerCase()
        if (!name) return "—"
        if (iso) return "ISO"
        if (name.endsWith(".zst")) return "RAW · Zstandard"
        if (name.endsWith(".gz") || name.endsWith(".installer.img")) return "RAW · gzip"
        if (name.endsWith(".xz")) return "RAW · XZ"
        return "RAW"
    }

    implicitHeight: details.implicitHeight + 2 * inset
    radius: Style.sectionBorderRadius
    color: Style.tint(Style.surface, Style.bg, 0.18)
    border.color: Style.tint(color, Style.text, 0.05)

    component DetailRow: RowLayout {
        id: row
        required property string label
        required property string value
        Layout.fillWidth: true
        spacing: Style.spacingSmallPlus
        Text {
            Layout.fillWidth: true
            Layout.minimumHeight: Style.scaled(20)
            text: row.label
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(13)
            color: Style.muted
            verticalAlignment: Text.AlignVCenter
            wrapMode: Text.WordWrap
        }
        Text {
            text: row.value || "—"
            textFormat: Text.PlainText
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(13)
            font.weight: Style.fontWeightMedium
            color: Style.text
        }
    }

    ColumnLayout {
        id: details
        anchors.fill: parent
        anchors.margins: card.inset
        anchors.leftMargin: card.sideInset
        anchors.rightMargin: card.sideInset
        spacing: card.compact ? Style.spacingTiny : Style.spacingSmallPlus

        Text {
            Layout.minimumHeight: Style.scaled(22)
            Layout.bottomMargin: Style.scaled(4)
            text: qsTr("Image details")
            font.family: Style.fontFamily
            font.pixelSize: Style.scaled(16)
            font.weight: Style.fontWeightSemiBold
            font.letterSpacing: -0.4
            color: Style.text
            Accessible.role: Accessible.Heading
        }
        DetailRow { label: qsTr("Download size"); value: card.downloadSize }
        DetailRow { label: qsTr("Minimum drive size"); value: card.driveSize }
        DetailRow { label: qsTr("Format"); value: card.imageFormat }
        DetailRow { label: qsTr("Release date"); value: card.releaseDate }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Style.scaled(4)
            Layout.bottomMargin: Style.spacingXXSmall
            implicitHeight: 1
            color: Style.tint(card.color, Style.text, 0.10)
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: Style.scaled(7)
            Text {
                Layout.minimumHeight: Style.scaled(20)
                text: qsTr("Filename")
                font.family: Style.fontFamily
                font.pixelSize: Style.scaled(13)
                color: Style.muted
            }
            Text {
                Layout.fillWidth: true
                Layout.minimumHeight: Style.scaled(18)
                text: card.filename || "—"
                textFormat: Text.PlainText
                font.family: Style.fontFamilyMono
                font.pixelSize: Style.scaled(12)
                font.letterSpacing: -0.2
                color: Style.tint(Style.text, Style.muted, 0.45)
                wrapMode: Text.WrapAnywhere
                Accessible.name: qsTr("Will download: %1").arg(text)
            }
        }
    }
}
