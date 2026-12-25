pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb.Bar
import Yasb.Themes

// The tooltip on the Displays button, styled like its popup. Put it last in a widget, with its text:
//
//   DisplaysTooltip {
//       bar: root.bar
//       text: root.tooltipText
//   }
//
// It fills the widget, shows after a pause while the pointer rests there, and stays away once the widget is pressed,
// so it never covers the popup the press opens. Pointer handlers don't take clicks from the widget.
Item {
    id: tip

    required property BarBase bar
    property string text
    property int delay: 500

    readonly property Theme theme: bar.theme
    readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property
    property bool pressedSinceEnter: false

    anchors.fill: parent

    HoverHandler {
        id: hover

        onHoveredChanged: {
            if (!hovered)
                tip.pressedSinceEnter = false
        }
    }

    PointHandler {
        acceptedButtons: Qt.AllButtons
        onActiveChanged: {
            if (active)
                tip.pressedSinceEnter = true
        }
    }

    ToolTip {
        id: toolTip

        popupType: Popup.Window
        visible: hover.hovered && !tip.pressedSinceEnter && tip.text !== ""
        delay: tip.delay
        text: tip.text
        x: Math.round((tip.width - implicitWidth) / 2)
        // Away from the bar's edge
        y: tip.bar.edge === "bottom" ? -implicitHeight - tip.theme.popup.gap : tip.height + tip.theme.popup.gap
        leftPadding: 10
        rightPadding: 10
        topPadding: 6
        bottomPadding: 6

        contentItem: Text {
            text: toolTip.text
            textFormat: Text.PlainText
            color: tip.theme.colors.text
            font.family: tip.theme.popup.font.family
            font.pixelSize: 12
        }

        background: Rectangle {
            color: tip.theme.popup.background
            border.color: tip.theme.popup.border
            radius: tip.purr?.itemRadius ?? 4
        }
    }
}
