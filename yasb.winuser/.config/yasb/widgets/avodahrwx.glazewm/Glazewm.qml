pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Themes
import Yasb.Widgets
import "glazewm-logic.js" as Logic

// GlazeWM for Catelier: GlazeWM's workspaces, the direction new windows open in, and the active binding mode, each
// shown only while it's useful. Click the direction to switch it, or the binding mode to leave it. The widget hides
// while GlazeWM (https://github.com/glzr-io/glazewm) isn't running.
Item {
    id: root

    component Settings: QtObject {
        required property Theme theme
        readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property

        // GlazeWM's IPC server
        property string serverUri: "ws://localhost:6123"
        // "auto": only while a binding mode is on. Or "always" or "never"
        property string showBindingMode: "auto"
        // "auto": while GlazeWM runs. Or "always" or "never"
        property string showDirection: "auto"
        // Workspace buttons, passed to YASB's GlazewmWorkspaces
        property bool monitorExclusive: true
        property bool enableScrollSwitching: true
        property int workspaceSpacing: purr?.workspaceSpacing ?? 4
        // Space between the parts
        property int spacing: purr ? Math.round(purr.widgetSpacing / 2) : 6
        property color textColor: theme.colors.text
        property color focusedWorkspaceColor: Qt.alpha(theme.colors.accent, 0.3)
        property color activeWorkspaceColor: theme.colors.selected
        property color hoveredWorkspaceColor: theme.colors.hover
        property color directionColor: theme.colors.textSecondary
        // A binding mode waits for you to finish it, so it's peach
        property color bindingModeColor: theme.colors.warning
        // Labels on the bar take the bar's font; parts set here replace the bar's
        property font font
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property var parts: Logic.parts({ connected: tiling.connected, bindingActive: modes.active },
        { showBindingMode: settings.showBindingMode, showDirection: settings.showDirection })
    readonly property bool shown: parts.bindingMode || parts.direction || parts.workspaces

    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: row.implicitHeight
    visible: shown

    GlazewmTiling {
        id: tiling

        serverUri: root.settings.serverUri
    }

    GlazewmBindingModes {
        id: modes

        serverUri: root.settings.serverUri
    }

    Row {
        id: row

        height: parent.height

        Item {
            id: modePart

            width: root.parts.bindingMode ? modeLabel.implicitWidth + root.settings.spacing : 0
            height: parent.height
            clip: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Binding mode: %1").arg(modeLabel.text)
            Accessible.onPressAction: modes.disableBindingMode()

            Behavior on width {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            Label {
                id: modeLabel

                anchors.verticalCenter: parent.verticalCenter
                text: modes.active ? modes.displayName : qsTr("No mode")
                textFormat: Text.PlainText
                color: root.settings.bindingModeColor
                font: root.settings.font
            }

            MouseArea {
                anchors.fill: parent
                enabled: modes.active
                cursorShape: Qt.PointingHandCursor
                onClicked: modes.disableBindingMode()
            }

            CatelierTooltip {
                bar: root.bar
                text: modes.active ? qsTr("Click to leave %1").arg(modes.displayName) : ""
            }
        }

        Item {
            id: directionPart

            width: root.parts.direction ? glyph.width + root.settings.spacing : 0
            height: parent.height
            clip: true
            Accessible.role: Accessible.Button
            Accessible.name: Logic.directionLabel(tiling.direction)
            Accessible.onPressAction: tiling.toggleTilingDirection()

            Behavior on width {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            LayoutGlyph {
                id: glyph

                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 12
                tiles: Logic.directionTiles(tiling.direction)
                color: root.settings.directionColor
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: tiling.toggleTilingDirection()
            }

            CatelierTooltip {
                bar: root.bar
                text: Logic.directionLabel(tiling.direction)
            }
        }

        GlazewmWorkspaces {
            id: workspaceButtons

            anchors.verticalCenter: parent.verticalCenter
            bar: root.bar
            visible: root.parts.workspaces

            settings {
                serverUri: root.settings.serverUri
                monitorExclusive: root.settings.monitorExclusive
                hideIfOffline: true
                offlineLabel: ""
                enableScrollSwitching: root.settings.enableScrollSwitching
                spacing: root.settings.workspaceSpacing
                textColor: root.settings.textColor
                focusedColor: root.settings.focusedWorkspaceColor
                activeColor: root.settings.activeWorkspaceColor
                hoveredColor: root.settings.hoveredWorkspaceColor
            }
        }
    }
}
