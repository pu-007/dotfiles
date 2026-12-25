pragma ComponentBehavior: Bound

import QtQuick

// A small drawing of a window layout: one outlined tile for each window position, as [x, y, width, height] fractions
Item {
    id: glyph

    property var tiles: []
    property color color

    implicitWidth: 16
    implicitHeight: 12

    Repeater {
        model: glyph.tiles

        Rectangle {
            required property var modelData

            x: Math.round(modelData[0] * glyph.width)
            y: Math.round(modelData[1] * glyph.height)
            width: Math.max(2, Math.round((modelData[0] + modelData[2]) * glyph.width) - x - 1)
            height: Math.max(2, Math.round((modelData[1] + modelData[3]) * glyph.height) - y - 1)
            radius: 1
            color: Qt.alpha(glyph.color, 0.25)
            border.width: 1
            border.color: glyph.color
        }
    }
}
