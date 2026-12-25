pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import Yasb.Widgets
import "komorebi-logic.js" as Logic

// Komorebi for Catelier: komorebi's workspaces, a small drawing of the active workspace's layout, and komorebi's state,
// each shown only while it's useful. Click the drawing for a menu of layouts, or middle-click it for monocle. Click the
// state for start, stop, reload and pause. Without komorebi (https://github.com/LGUG2Z/komorebi) installed, the widget
// hides.
Item {
    id: root

    component Icons: QtObject {
        property string control
        property string start
        property string stop
        property string reload
        property string pause
    }

    component Settings: QtObject {
        required property Theme theme
        readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property

        // "always": on the bar, so komorebi can be stopped, reloaded or paused at any time. "auto" shows it only while
        // komorebi is stopped or paused, and "never" hides it
        property string showControl: "always"
        // "auto": only while komorebi runs, isn't paused, and the active workspace tiles. Or "always" or "never"
        property string showLayout: "auto"
        // Layouts in the layout menu, as komorebic names them
        property list<string> layouts: ["bsp", "columns", "rows", "grid", "scrolling", "vertical-stack",
            "horizontal-stack", "ultrawide-vertical-stack", "right-main-vertical-stack"]
        // komorebic, or its full path, and the arguments each button passes to it
        property string komorebic: "komorebic"
        property list<string> startArgs: ["start"]
        property list<string> stopArgs: ["stop"]
        property list<string> reloadArgs: ["reload-configuration"]
        property list<string> pauseArgs: ["toggle-pause"]
        // Workspace buttons, passed to YASB's KomorebiWorkspaces. Labels can use {name}, {index} and {monitor_index}.
        // {name} is the workspace's name in komorebi.json, or its number when it has none; {index} starts again on
        // each monitor
        property bool hideEmptyWorkspaces: false
        property string emptyLabel: "{name}"
        property string populatedLabel: "{name}"
        property string activeLabel: "{name}"
        property bool enableScrollSwitching: true
        property real emptyOpacity: 0.55
        property int workspacePaddingX: purr?.workspacePaddingX ?? 8
        property int workspacePaddingY: purr?.workspacePaddingY ?? 4
        property int workspaceSpacing: purr?.workspaceSpacing ?? 4
        // Space between the parts
        property int spacing: purr ? Math.round(purr.widgetSpacing / 2) : 6
        property color textColor: theme.colors.text
        property color activeWorkspaceColor: Qt.alpha(theme.colors.accent, 0.3)
        property color hoveredWorkspaceColor: theme.colors.hover
        // Behind komorebi's icon while the pointer is over it, since a click opens the popup
        property color hoveredControlColor: theme.colors.hover
        property color layoutColor: theme.colors.textSecondary
        // komorebi's state. Running isn't colored: color means something needs you
        property color runningColor: theme.colors.textSecondary
        property color pausedColor: theme.colors.warning
        property color stoppedColor: theme.colors.critical
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        readonly property Icons icons: Icons {
            control: "\uf0e2"
            start: "\ue768"
            stop: "\ue71a"
            reload: "\ue72c"
            pause: "\ue769"
        }
        property real itemRadius: purr?.itemRadius ?? 4
        property int popupWidth: 300
        property int popupPadding: purr?.popupPadding ?? 12
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        property int menuWidth: 240
        property color menuColor: theme.menu.background
        property color menuBorderColor: theme.menu.border
        property color menuTextColor: theme.colors.text
        property real menuRadius: theme.menu.radius
        property font menuFont: theme.menu.font
        property int menuOpenDuration: theme.menu.openDuration
    }

    // A button in the popup
    component ActionButton: Rectangle {
        id: button

        required property Settings settings
        required property Theme theme
        required property string icon
        required property string label

        signal triggered()

        implicitWidth: buttonRow.implicitWidth + 24
        implicitHeight: 32
        radius: settings.itemRadius
        color: !enabled ? theme.colors.control : buttonArea.pressed ? theme.colors.controlPressed
            : buttonArea.containsMouse ? theme.colors.controlHover : theme.colors.control
        border.width: 1
        border.color: theme.colors.controlBorder
        opacity: enabled ? 1 : 0.5
        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: {
            if (enabled)
                triggered()
        }

        Row {
            id: buttonRow

            anchors.centerIn: parent
            spacing: 6

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: button.icon
                textFormat: Text.PlainText
                color: button.settings.popupTextColor
                font.family: button.settings.popupIconFont.family
                font.weight: button.settings.popupIconFont.weight
                font.variableAxes: button.settings.popupIconFont.variableAxes
                font.pixelSize: 14
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: button.label
                textFormat: Text.PlainText
                color: button.settings.popupTextColor
                font: button.settings.popupFont
            }
        }

        MouseArea {
            id: buttonArea

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.triggered()
        }
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property string edge: bar.edge
    // null until known. A full path counts as installed; a bare name is looked up on PATH
    property var installed: /[\\/]/.test(settings.komorebic) ? true : null
    readonly property var activeWorkspace: komorebi.workspaces.find(workspace => workspace.active) ?? null
    readonly property string komorebiState: Logic.controlState(komorebi.connected, komorebi.paused)
    readonly property bool stopped: komorebiState === "stopped"
    // The open layout menu's window, or null
    property var openMenu: null
    property real layoutMenuClosedAt: 0

    // YASB's listener can take seconds to connect at startup; until it has, or this grace has passed, stay hidden
    property bool settled: false
    readonly property bool settling: !komorebi.connected && !settled
    readonly property var parts: settling ? { control: false, layout: false, workspaces: false } : Logic.parts({
        installed: installed === true,
        connected: komorebi.connected,
        paused: komorebi.paused,
        tile: activeWorkspace?.tile ?? false,
    }, { showControl: settings.showControl, showLayout: settings.showLayout })
    readonly property bool shown: parts.control || parts.layout || parts.workspaces
    readonly property color stateColor: stopped ? settings.stoppedColor
        : komorebiState === "paused" ? settings.pausedColor : settings.runningColor
    readonly property string stateText: stopped ? qsTr("Stopped")
        : komorebiState === "paused" ? qsTr("Paused") : qsTr("Running")
    readonly property string versionText: String(versionReader.output ?? "").split("\n")[0].trim()
    readonly property string layoutName: Logic.layoutLabel(activeWorkspace?.layout ?? "", activeWorkspace?.monocle ?? false)

    function runKomorebic(args: var) {
        komorebicRun.command = [settings.komorebic].concat(args)
        komorebicRun.run()
    }

    // Monocle acts on the focused workspace of the focused monitor, so focus this bar's monitor first
    function toggleMonocle() {
        if (komorebi.monitorIndex < 0)
            return
        monocleFocus.command = [settings.komorebic, "focus-monitor", String(komorebi.monitorIndex)]
        monocleFocus.run()
    }

    function setLayout(layout: string) {
        if (komorebi.monitorIndex < 0 || !activeWorkspace)
            return
        runKomorebic(["workspace-layout", String(komorebi.monitorIndex), String(activeWorkspace.index), layout])
    }

    // Under the control part, on the bar's side away from the screen edge, kept on the screen
    function placePopup() {
        const start = controlPart.mapToGlobal(0, 0)
        const gap = settings.popupGap
        let px = start.x + (controlPart.width - popup.width) / 2
        let py = edge === "bottom" ? start.y - popup.height - gap : start.y + controlPart.height + gap
        const screen = root.Screen
        px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - popup.width - 8))
        py = Math.max(screen.virtualY + 8, Math.min(py, screen.virtualY + screen.desktopAvailableHeight - popup.height - 8))
        popup.x = Math.round(px)
        popup.y = Math.round(py)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        versionReader.run()
        placePopup()
        popup.open()
    }

    function toggleLayoutMenu() {
        if (openMenu) {
            openMenu.close()
            return
        }
        // The press that opened the menu's window away from the drawing already closed it; don't reopen on that click
        if (Date.now() - layoutMenuClosedAt < 300)
            return
        const screen = root.Screen
        const start = layoutPart.mapToGlobal(0, 0)
        openMenu = layoutMenuWindow.createObject(null, {
            position: Qt.point(start.x, start.y + layoutPart.height + settings.popupGap),
            area: Qt.rect(screen.virtualX, screen.virtualY, screen.width, screen.height)
        })
    }

    implicitWidth: shown ? row.implicitWidth : 0
    implicitHeight: row.implicitHeight
    visible: shown

    Component.onCompleted: {
        if (installed === null)
            finder.run()
    }

    // The popup is a separate window, so hide it when the widget is destroyed
    Component.onDestruction: {
        popup.hide()
        openMenu?.close()
    }

    KomorebiWorkspacesModel {
        id: komorebi

        screenName: root.bar.screenName
    }

    Process {
        id: finder

        command: ["where.exe", root.settings.komorebic]
        onFinished: root.installed = true
        onFailed: root.installed = false
    }

    Process {
        id: komorebicRun
    }

    Process {
        id: monocleFocus

        onFinished: root.runKomorebic(["toggle-monocle"])
    }

    Timer {
        running: true
        interval: 6000
        onTriggered: root.settled = true
    }

    // The menu belongs to the layout part and the popup to the control part, so each goes when its part does
    onPartsChanged: {
        if (!parts.layout && openMenu)
            openMenu.close()
        if (!parts.control && popup.visible)
            popup.close()
    }

    Process {
        id: versionReader

        command: [root.settings.komorebic, "--version"]
    }

    // Hides the popup with the bar, and keeps it next to the widget when the bar moves or the popup grows
    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (!root.Window.window?.visible)
                popup.hide()
        }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) root.placePopup() }
    }

    Row {
        id: row

        height: parent.height

        Item {
            id: controlPart

            width: root.parts.control ? controlIcon.implicitWidth
                + (root.parts.layout || root.parts.workspaces ? root.settings.spacing : 0) : 0
            height: parent.height
            // Clipped only while it shrinks away, so the hover highlight can reach past the icon
            clip: !root.parts.control || width < controlIcon.implicitWidth
            Accessible.role: Accessible.Button
            Accessible.ignored: !root.parts.control
            Accessible.name: qsTr("komorebi: %1").arg(root.stateText)
            Accessible.onPressAction: root.togglePopup()

            Behavior on width {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            // The same highlight the Taboret layout draws behind widgets that open a popup: 4 px past the icon each
            // way, as tall as a tray icon's box
            Rectangle {
                x: -4
                anchors.verticalCenter: parent.verticalCenter
                width: controlIcon.implicitWidth + 8
                height: Math.min(parent.height, root.settings.iconSize + 8)
                radius: root.settings.itemRadius
                color: root.settings.hoveredControlColor
                opacity: controlHover.hovered ? 1 : 0

                Behavior on opacity {
                    NumberAnimation { duration: 120 }
                }
            }

            Text {
                id: controlIcon

                anchors.verticalCenter: parent.verticalCenter
                text: root.settings.icons.control
                textFormat: Text.PlainText
                color: root.stateColor
                font.family: root.settings.iconFont.family
                font.weight: root.settings.iconFont.weight
                font.variableAxes: root.settings.iconFont.variableAxes
                font.pixelSize: root.settings.iconSize
            }

            // A handler, which the tooltip's own hover area above it doesn't take the pointer from
            HoverHandler {
                id: controlHover
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.togglePopup()
            }

            CatelierTooltip {
                bar: root.bar
                text: qsTr("komorebi: %1").arg(root.stateText)
            }
        }

        Item {
            id: layoutPart

            width: root.parts.layout ? glyph.width + (root.parts.workspaces ? root.settings.spacing : 0) : 0
            height: parent.height
            clip: true
            Accessible.role: Accessible.Button
            Accessible.ignored: !root.parts.layout
            Accessible.name: qsTr("Layout: %1").arg(root.layoutName)
            Accessible.onPressAction: root.toggleLayoutMenu()

            Behavior on width {
                NumberAnimation { duration: 150; easing.type: Easing.OutCubic }
            }

            LayoutGlyph {
                id: glyph

                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 12
                tiles: Logic.tiles(root.activeWorkspace?.layout ?? "", root.activeWorkspace?.monocle ?? false)
                color: root.settings.layoutColor
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton)
                        root.toggleMonocle()
                    else
                        root.toggleLayoutMenu()
                }
            }

            CatelierTooltip {
                bar: root.bar
                text: root.layoutName
            }
        }

        KomorebiWorkspaces {
            id: workspaceButtons

            anchors.verticalCenter: parent.verticalCenter
            bar: root.bar
            visible: root.parts.workspaces

            settings {
                hideIfOffline: true
                offlineLabel: ""
                floatOverrideLabel: ""
                hideEmptyWorkspaces: root.settings.hideEmptyWorkspaces
                emptyLabel: root.settings.emptyLabel
                populatedLabel: root.settings.populatedLabel
                activeLabel: root.settings.activeLabel
                enableScrollSwitching: root.settings.enableScrollSwitching && !root.openMenu
                emptyOpacity: root.settings.emptyOpacity
                horizontalPadding: root.settings.workspacePaddingX
                verticalPadding: root.settings.workspacePaddingY
                spacing: root.settings.workspaceSpacing
                textColor: root.settings.textColor
                activeColor: root.settings.activeWorkspaceColor
                hoveredColor: root.settings.hoveredWorkspaceColor
            }
        }
    }

    // The layout menu sits in a window of its own, sized to the menu: Qt's popup windows are cut short on a monitor
    // whose scale differs from the primary's. A press outside takes the window's focus and closes it
    Component {
        id: layoutMenuWindow

        Window {
            id: menuWindow

            required property point position
            required property rect area

            readonly property real wantedX: position.x
            readonly property real wantedY: root.edge === "bottom" ? position.y - height : position.y

            flags: Qt.Tool | Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint | Qt.NoDropShadowWindowHint
            color: "transparent"
            x: Math.max(area.x, Math.min(wantedX, area.x + area.width - width))
            y: Math.max(area.y, Math.min(wantedY, area.y + area.height - height))
            width: layoutMenu.width
            height: layoutMenu.implicitHeight

            Component.onCompleted: {
                show()
                requestActivate()
                layoutMenu.open()
            }

            onActiveChanged: {
                if (!active)
                    close()
            }

            onVisibleChanged: {
                if (!visible) {
                    root.layoutMenuClosedAt = Date.now()
                    root.openMenu = null
                    destroy()
                }
            }

            // Wheel events over the menu must not reach the workspaces' scroll-to-switch
            WheelHandler {
                onWheel: event => event.accepted = true
            }

            Menu {
                id: layoutMenu

                popupType: Popup.Item
                // Escape closes it, a press outside takes the window's focus
                closePolicy: Popup.CloseOnEscape
                onClosed: menuWindow.close()
                enter: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: root.settings.menuOpenDuration; easing.type: Easing.OutCubic }
                }
                topInset: 0
                leftInset: 0
                rightInset: 0
                bottomInset: 0
                font: root.settings.menuFont
                palette.active.text: root.settings.menuTextColor
                palette.inactive.text: root.settings.menuTextColor

                background: Rectangle {
                    implicitWidth: root.settings.menuWidth
                    radius: root.settings.menuRadius
                    color: root.settings.menuColor
                    border.color: root.settings.menuBorderColor
                }

                Instantiator {
                    model: root.settings.layouts

                    delegate: MenuItem {
                        id: layoutItem

                        required property string modelData

                        text: Logic.layoutLabel(modelData, false)
                        checkable: true
                        checked: Logic.layoutKey(root.activeWorkspace?.layout ?? "") === modelData
                        onTriggered: root.setLayout(modelData)

                        contentItem: Row {
                            spacing: 10

                            LayoutGlyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16
                                height: 12
                                tiles: Logic.tiles(layoutItem.modelData, false)
                                color: layoutItem.checked ? root.theme.colors.accent : root.settings.menuTextColor
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: layoutItem.text
                                textFormat: Text.PlainText
                                font: layoutItem.font
                                color: root.settings.menuTextColor
                            }
                        }
                    }

                    onObjectAdded: (index, object) => layoutMenu.insertItem(index, object)
                    onObjectRemoved: (index, object) => layoutMenu.removeItem(object)
                }
            }
        }
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: "komorebi"
        width: root.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: controlPart
        font: root.settings.popupFont
        theme: root.theme
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: root.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: root.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (!visible)
                reveal = 0
        }

        Rectangle {
            id: surface

            anchors.fill: parent
            radius: root.settings.popupRadius
            color: root.settings.popupColor
            border.width: 1
            border.color: root.settings.popupBorderColor
            opacity: popup.reveal
            scale: 0.85 + popup.reveal * 0.15
            transformOrigin: root.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                id: popupContent

                width: parent.width
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.settings.popupPadding

                    Text {
                        Layout.fillWidth: true
                        text: "komorebi"
                        textFormat: Text.PlainText
                        color: root.settings.popupTextColor
                        font: root.settings.popupTitleFont
                    }

                    Text {
                        text: root.stateText
                        textFormat: Text.PlainText
                        color: root.stateColor
                        font: root.settings.popupFont
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: root.settings.popupDividerColor
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: root.settings.popupPadding
                    Layout.rightMargin: root.settings.popupPadding
                    Layout.topMargin: root.settings.popupPadding
                    visible: text !== ""
                    text: root.versionText
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: root.settings.popupSecondaryTextColor
                    font: root.settings.popupFont
                }

                Flow {
                    Layout.fillWidth: true
                    Layout.margins: root.settings.popupPadding
                    spacing: 8

                    ActionButton {
                        settings: root.settings
                        theme: root.theme
                        icon: root.stopped ? root.settings.icons.start : root.settings.icons.stop
                        label: root.stopped ? qsTr("Start") : qsTr("Stop")
                        onTriggered: root.runKomorebic(root.stopped ? root.settings.startArgs : root.settings.stopArgs)
                    }

                    ActionButton {
                        settings: root.settings
                        theme: root.theme
                        enabled: !root.stopped
                        icon: root.settings.icons.reload
                        label: qsTr("Reload")
                        onTriggered: root.runKomorebic(root.settings.reloadArgs)
                    }

                    ActionButton {
                        settings: root.settings
                        theme: root.theme
                        enabled: !root.stopped
                        icon: root.komorebiState === "paused" ? root.settings.icons.start : root.settings.icons.pause
                        label: root.komorebiState === "paused" ? qsTr("Resume") : qsTr("Pause")
                        onTriggered: root.runKomorebic(root.settings.pauseArgs)
                    }
                }
            }
        }
    }
}
