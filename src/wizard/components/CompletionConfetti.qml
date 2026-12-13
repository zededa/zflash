// SPDX-License-Identifier: Apache-2.0

pragma ComponentBehavior: Bound

import QtQuick
import RpiImager

// A single clock drives both fans of paper. The Done page unloads the entire
// effect after the last piece has faded, even if the page stays open.
Item {
    id: burst
    required property real originY
    signal finished()

    readonly property var colors: [Style.accent, Style.ok, "#ff682c", "#ffbf47",
                                   Style.dark ? "#bc9bff" : "#8054d9", "#f26893"]
    property real seconds
    NumberAnimation on seconds {
        from: 0
        to: 2
        duration: 2000
        easing.type: Easing.Linear
        onFinished: burst.finished()
    }

    Repeater {
        model: 96
        Rectangle {
            id: paper
            required property int index

            // Stagger the launch and sample the flight parameters just once.
            readonly property int side: index % 2 ? 1 : -1
            readonly property real delay: Math.random() * 0.12
            readonly property real life: 1.25 + Math.random() * 0.62
            readonly property real reach: Math.random() * 1.13 - 0.13
            readonly property real lift: reach < 0.1 ? 0.82 + Math.random() * 0.54
                                                     : 0.12 + Math.random() * 1.18
            readonly property real fallSpeed: 155 + Math.random() * 130
            readonly property real phase: Math.random() * Math.PI * 2
            readonly property real spin: (Math.random() - 0.5) * 900
            readonly property real size: Style.scaled(4 + Math.random() * 3)
            readonly property bool round: index % 5 === 0
            width: size
            height: round ? size : size * (index % 3 ? 1.9 : 1.15)
            radius: round ? size / 2 : 1
            antialiasing: true
            color: burst.colors[(index + Math.floor(index / burst.colors.length)) % burst.colors.length]

            // Gravity with linear drag gives a fast outward kick, then a
            // fluttering descent at terminal speed. Distances are in pixels.
            readonly property real age: Math.max(0, burst.seconds - delay)
            readonly property real travel: 1 - Math.exp(-4 * age)
            readonly property real flutter: Math.sin(phase + age * (7 + Math.abs(spin) * 0.01))
            readonly property real offset: Style.scaled(35) + travel *
                (reach * (burst.width / 2 - Style.scaled(48)) + Style.scaled(12) * flutter)
            x: burst.width / 2 + side * offset - width / 2
            y: burst.originY + fallSpeed * age
               - (Math.min(burst.originY, Style.scaled(220)) * lift + fallSpeed * 0.2) * travel
            rotation: phase * 180 / Math.PI + spin * age
            transform: Scale {
                origin.x: paper.width / 2
                xScale: paper.round ? 1 : 0.3 + 0.7 * Math.abs(paper.flutter)
            }

            // Keep the checkmark, heading and file path clear as the paper falls.
            readonly property real markClearance:
                (Math.hypot(offset, y - burst.originY) - Style.scaled(36)) / Style.scaled(12)
            readonly property real clearance: Math.max(
                (burst.originY + Style.scaled(50) - y) / Style.scaled(30),
                (offset - burst.width * 0.35) / (burst.width * 0.08))
            opacity: Math.max(0, Math.min(1, age / 0.05, (life - age) / 0.25, clearance, markClearance))
        }
    }
}
