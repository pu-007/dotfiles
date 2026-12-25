pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes

Item {
    id: root

    component Icons: QtObject {
        property string start
        property string stop
        property string reload
        property string pause
        property string resume
    }

    component Settings: QtObject {
        required property Theme theme

        // What starts and stops together with komorebi: "whkd", "masir" and "bar" (komorebi's own bar), [] for nothing
        property list<string> startWith: ["whkd"]
        // Path of komorebi.json, such as "C:/Users/you/komorebi.json", empty for komorebi's own choice
        property string configPath: ""
        property string komorebic: "komorebic.exe"
        // Keys that open the popup, such as "alt+shift+k", empty for none
        property string hotkey: ""
        // The layout on the bar: "icon", "text" or "both"; a vertical bar always shows the icon
        property string barDisplay: "icon"
        property string pausedLabel: qsTr("Paused")
        property string stoppedLabel: qsTr("Stopped")
        // The layouts in the popup, in this order
        property list<string> layouts: ["BSP", "Columns", "Rows", "VerticalStack", "RightMainVerticalStack",
            "HorizontalStack", "UltrawideVerticalStack", "Grid", "Scrolling"]
        // The drawing of the layout on the bar, in pixels
        property int layoutWidth: 19
        property int layoutHeight: 15
        // Where the popup lines up with the widget: left, center or right; top, center or bottom on a vertical bar
        property string popupAlignment: "center"
        property int popupWidth: 344
        readonly property Icons icons: Icons {
            start: "\ue768"
            stop: "\ue71a"
            reload: "\ue72c"
            pause: "\ue769"
            resume: "\ue768"
        }
        property int iconSize: theme.bar.iconFont.pixelSize
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        // Labels on the bar take the bar's font; parts set here replace the bar's
        property font font
        property color textColor: theme.colors.text
        property color pausedColor: theme.colors.warning
        property color stoppedColor: theme.colors.critical
        // The popup: the theme's, unless set here
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupDividerColor: theme.colors.divider
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDisabledTextColor: theme.colors.textDisabled
        property color popupHoverColor: theme.colors.hover
        property color popupSelectedColor: theme.colors.selected
        property color popupErrorColor: theme.colors.critical
        property color layoutColor: theme.colors.textTertiary
        property color activeLayoutColor: theme.colors.accent
        property color buttonColor: theme.colors.control
        property color buttonHoverColor: theme.colors.controlHover
        property color buttonPressedColor: theme.colors.controlPressed
        property color buttonBorderColor: theme.colors.controlBorder
        property color activeButtonColor: theme.colors.accent
        property color activeButtonTextColor: theme.colors.textOnAccent
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 12
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        popupIconFont.pixelSize: 16
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property string edge: bar.edge
    readonly property bool connected: komorebi.connected
    readonly property bool online: connected && !komorebi.paused
    readonly property var workspace: komorebi.workspaces.find(workspace => workspace.active) ?? null
    // The window of the workspace furthest in front, 0 for none. Known while the popup is open
    readonly property int frontWindow: {
        const windows = (windowList.item as WindowList)?.windows ?? []
        const managed = workspace?.icons.map(icon => icon.hwnd) ?? []
        return windows.find(window => managed.includes(window.hwnd))?.hwnd ?? 0
    }
    readonly property bool frontWindowFloats: frontWindow !== 0
        && !tiled.workspaces.find(workspace => workspace.active)?.icons.some(icon => icon.hwnd === frontWindow)
    // Monocle does nothing on a floating window, and maximize can take another one
    readonly property bool canExpand: frontWindow !== 0 && !frontWindowFloats
    // komorebic takes the monitor and workspace as numbers from 0
    readonly property list<string> target: [String(komorebi.monitorIndex), String(workspace?.index ?? 0)]
    readonly property string stateText: pending || (!connected ? settings.stoppedLabel
        : komorebi.paused ? settings.pausedLabel : qsTr("Running"))

    // Each layout by komorebi's name for it: komorebic's name, the text, and its windows as [x, y, width, height]
    readonly property var layoutInfo: ({
        BSP: { command: "bsp", text: qsTr("BSP"),
            tiles: [[0, 0, 1/2, 1], [1/2, 0, 1/2, 1/2], [1/2, 1/2, 1/4, 1/2], [3/4, 1/2, 1/4, 1/2]] },
        Columns: { command: "columns", text: qsTr("Columns"),
            tiles: [[0, 0, 1/4, 1], [1/4, 0, 1/4, 1], [1/2, 0, 1/4, 1], [3/4, 0, 1/4, 1]] },
        Rows: { command: "rows", text: qsTr("Rows"),
            tiles: [[0, 0, 1, 1/4], [0, 1/4, 1, 1/4], [0, 1/2, 1, 1/4], [0, 3/4, 1, 1/4]] },
        VerticalStack: { command: "vertical-stack", text: qsTr("Vertical stack"),
            tiles: [[0, 0, 1/2, 1], [1/2, 0, 1/2, 1/3], [1/2, 1/3, 1/2, 1/3], [1/2, 2/3, 1/2, 1/3]] },
        RightMainVerticalStack: { command: "right-main-vertical-stack", text: qsTr("Right main"),
            tiles: [[1/2, 0, 1/2, 1], [0, 0, 1/2, 1/3], [0, 1/3, 1/2, 1/3], [0, 2/3, 1/2, 1/3]] },
        HorizontalStack: { command: "horizontal-stack", text: qsTr("Horizontal stack"),
            tiles: [[0, 0, 1, 1/2], [0, 1/2, 1/3, 1/2], [1/3, 1/2, 1/3, 1/2], [2/3, 1/2, 1/3, 1/2]] },
        UltrawideVerticalStack: { command: "ultrawide-vertical-stack", text: qsTr("Ultrawide"),
            tiles: [[1/4, 0, 1/2, 1], [0, 0, 1/4, 1], [3/4, 0, 1/4, 1/2], [3/4, 1/2, 1/4, 1/2]] },
        Grid: { command: "grid", text: qsTr("Grid"),
            tiles: [[0, 0, 1/2, 1/2], [1/2, 0, 1/2, 1/2], [0, 1/2, 1/2, 1/2], [1/2, 1/2, 1/2, 1/2]] },
        Scrolling: { command: "scrolling", text: qsTr("Scrolling"),
            tiles: [[0, 0, 1/6, 1], [1/6, 0, 2/3, 1], [5/6, 0, 1/6, 1]] }
    })
    readonly property var singleTile: [[0, 0, 1, 1]]
    readonly property var floatingTiles: [[0, 0, 1/2, 2/3], [1/2, 1/3, 1/2, 2/3]]
    readonly property var barTiles: !workspace || workspace.monocle || workspace.maximized ? singleTile
        : !workspace.tile ? floatingTiles : layoutInfo[workspace.layout]?.tiles ?? singleTile

    readonly property string layoutText: !workspace ? "" : workspace.monocle ? qsTr("Monocle")
        : workspace.maximized ? qsTr("Maximized") : !workspace.tile ? qsTr("Floating")
        : layoutInfo[workspace.layout]?.text ?? workspace.layout

    readonly property string barText: pending || (!connected ? settings.stoppedLabel
        : komorebi.paused ? settings.pausedLabel : settings.barDisplay !== "icon" ? layoutText : "")
    // "Starting..." and the like stand alone on the bar; a vertical bar has no room for them
    readonly property bool barTextOnly: pending !== "" && !bar.vertical

    // Commands still to run, one after the other
    property var queue: []
    // What komorebi is doing until it reports its new state, such as "Starting..."
    property string pending: ""
    // Whether komorebi should be running once it's done
    property bool expected: false
    property string error: ""
    // Until the popup has the focus back
    property bool stayOpen: false

    function run(commands: var) {
        error = ""
        queue = [...queue, ...commands]
        if (!komorebic.running)
            runNext()
    }

    function runNext() {
        if (queue.length === 0) {
            settle()
            return
        }
        const [next, ...rest] = queue
        queue = rest
        komorebic.command = [settings.komorebic, ...next]
        komorebic.run()
    }

    // The commands can finish before or after YASB sees komorebi start or stop
    function settle() {
        if (!komorebic.running && queue.length === 0 && connected === expected)
            pending = ""
    }

    function startCommand(): list<string> {
        return ["start", ...(settings.configPath ? ["--config", settings.configPath] : []), ...companions()]
    }

    function companions(): list<string> {
        return settings.startWith.map(name => "--" + name)
    }

    function start() {
        pending = qsTr("Starting...")
        expected = true
        run([startCommand()])
        popup.close()
    }

    function stop() {
        pending = qsTr("Stopping...")
        expected = false
        run([["stop", ...companions()]])
        popup.close()
    }

    function reload() {
        pending = qsTr("Reloading...")
        expected = true
        run([["stop", ...companions()], startCommand()])
        popup.close()
    }

    // Windows gives the focus to the bar when the popup closes, and komorebi acts on the window that has it
    function runOnWindow(command: string) {
        (windowList.item as WindowList).switchTo(frontWindow)
        popup.close()
        run([[command]])
    }

    // Komorebi gives the focus to the desktop when the focused workspace has no windows, which would close the popup
    function runAndStay(command: list<string>) {
        stayOpen = workspace.focused && workspace.windowCount === 0
        run([command])
    }

    function placePopup() {
        popup.place(root, edge, settings.popupGap, settings.popupAlignment)
    }

    function togglePopup() {
        if (popup.visible) {
            popup.close()
            return
        }
        placePopup()
        popup.open()
    }

    onConnectedChanged: {
        if (connected)
            error = ""
        settle()
    }

    implicitWidth: barRow.implicitWidth
    implicitHeight: barRow.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: qsTr("Komorebi, %1").arg(online && workspace ? layoutText : stateText)
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()
    Component.onDestruction: popup.hide()

    KomorebiWorkspacesModel {
        id: komorebi

        screenName: root.bar.screenName
        appIcons: ({ enabledActive: true })
    }

    // The same without the floating windows
    KomorebiWorkspacesModel {
        id: tiled

        screenName: root.bar.screenName
        appIcons: ({ enabledActive: true, hideFloating: true })
    }

    Loader {
        id: windowList

        active: popup.visible
        sourceComponent: WindowList {}
    }

    Connections {
        target: popup.window
        function onActiveChanged() {
            if (popup.window.active)
                root.stayOpen = false
            else if (root.stayOpen)
                (windowList.item as WindowList)?.takeFocus(popup.window)
        }
    }

    Process {
        id: komorebic

        onFinished: {
            // komorebic waits for komorebi, and succeeds even when it doesn't start
            if (String(output).includes("Running komorebi.exe directly")) {
                root.pending = ""
                const line = /at line (\d+) column/.exec(output)?.[1]
                root.error = line ? qsTr("Didn't start: config error, line %1").arg(line) : qsTr("Didn't start")
            }
            root.runNext()
        }
        onFailed: error => {
            root.queue = []
            root.pending = ""
            root.stayOpen = false
            const missing = /could not find (\w+), please make sure it is installed/.exec(error)?.[1]
            root.error = missing ? qsTr("Didn't start: %1 isn't installed").arg(missing)
                : error.replace(/^Exited with code \d+: (Error: )?/, "")
        }
    }

    Hotkey {
        keys: root.settings.hotkey
        onActivated: root.togglePopup()
    }

    Connections {
        target: root.Window.window
        function onVisibleChanged() { if (!root.Window.window?.visible) popup.hide() }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) root.placePopup() }
    }

    component Glyph: Text {
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        color: root.settings.popupTextColor
        font: root.settings.popupIconFont
    }

    component LayoutDrawing: Item {
        id: drawing

        required property var tiles
        required property color color
        property int gap: 2

        Repeater {
            model: drawing.tiles

            delegate: Rectangle {
                required property var modelData

                // Whole pixels, so the tiles stay sharp
                x: Math.round(modelData[0] * (drawing.width + drawing.gap))
                y: Math.round(modelData[1] * (drawing.height + drawing.gap))
                width: Math.round((modelData[0] + modelData[2]) * (drawing.width + drawing.gap)) - drawing.gap - x
                height: Math.round((modelData[1] + modelData[3]) * (drawing.height + drawing.gap)) - drawing.gap - y
                radius: 1
                color: drawing.color
            }
        }
    }

    component IconButton: AbstractButton {
        id: iconButton

        implicitWidth: 28
        implicitHeight: 28
        hoverEnabled: true
        Accessible.name: text

        property string glyph

        HoverHandler {
            enabled: iconButton.enabled
            cursorShape: Qt.PointingHandCursor
        }

        // Inside the popup and clear of the button: in a window of its own it would take the mouse from the button
        ToolTip {
            popupType: Popup.Item
            visible: iconButton.hovered
            text: iconButton.text
            y: iconButton.height + 6
        }

        contentItem: Glyph {
            text: iconButton.glyph
            color: iconButton.enabled ? root.settings.popupTextColor : root.settings.popupDisabledTextColor
        }

        background: Rectangle {
            radius: 4
            color: iconButton.hovered || iconButton.visualFocus ? root.settings.popupHoverColor : "transparent"
        }
    }

    component LayoutButton: AbstractButton {
        id: layoutButton

        required property string modelData
        readonly property var info: root.layoutInfo[modelData]
        readonly property bool active: root.workspace?.layout === modelData

        objectName: "layout-" + modelData
        hoverEnabled: true
        topPadding: 12
        bottomPadding: 8
        leftPadding: 4
        rightPadding: 4
        text: info.text
        Accessible.role: Accessible.RadioButton
        Accessible.checkable: true
        Accessible.checked: active
        onClicked: root.runAndStay(["workspace-layout", ...root.target, info.command])

        HoverHandler {
            enabled: layoutButton.enabled
            cursorShape: Qt.PointingHandCursor
        }

        contentItem: Column {
            spacing: 8

            LayoutDrawing {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 46
                height: 30
                gap: 3
                tiles: layoutButton.info.tiles
                color: !layoutButton.enabled ? root.settings.popupDisabledTextColor
                    : layoutButton.active ? root.settings.activeLayoutColor : root.settings.layoutColor
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: layoutButton.text
                textFormat: Text.PlainText
                font: root.settings.popupFont
                color: !layoutButton.enabled ? root.settings.popupDisabledTextColor
                    : layoutButton.active ? root.settings.popupTextColor : root.settings.popupSecondaryTextColor
            }
        }

        background: Rectangle {
            radius: 4
            color: layoutButton.active ? root.settings.popupSelectedColor
                : layoutButton.hovered || layoutButton.visualFocus ? root.settings.popupHoverColor : "transparent"
        }
    }

    component ToggleButton: AbstractButton {
        id: toggleButton

        property bool active

        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 32
        hoverEnabled: true
        Accessible.checkable: true
        Accessible.checked: active

        HoverHandler {
            enabled: toggleButton.enabled
            cursorShape: Qt.PointingHandCursor
        }

        contentItem: Text {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: toggleButton.text
            textFormat: Text.PlainText
            font: root.settings.popupFont
            color: !toggleButton.enabled ? root.settings.popupDisabledTextColor
                : toggleButton.active ? root.settings.activeButtonTextColor : root.settings.popupTextColor
        }

        background: Rectangle {
            radius: 4
            border.width: 1
            border.color: root.settings.buttonBorderColor
            color: toggleButton.active && toggleButton.enabled ? root.settings.activeButtonColor
                : toggleButton.pressed ? root.settings.buttonPressedColor
                : toggleButton.hovered || toggleButton.visualFocus ? root.settings.buttonHoverColor
                : root.settings.buttonColor
        }
    }

    Row {
        id: barRow

        height: parent.height
        spacing: 6

        LayoutDrawing {
            anchors.verticalCenter: parent.verticalCenter
            visible: root.online && !root.barTextOnly
                && (root.settings.barDisplay !== "text" || root.bar.vertical || root.layoutText === "")
            width: root.settings.layoutWidth
            height: root.settings.layoutHeight
            tiles: root.barTiles
            color: root.settings.textColor
        }

        Glyph {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.online && !root.barTextOnly
            text: root.connected ? root.settings.icons.pause : root.settings.icons.stop
            color: root.connected ? root.settings.pausedColor : root.settings.stoppedColor
            font.family: root.settings.iconFont.family
            font.weight: root.settings.iconFont.weight
            font.variableAxes: root.settings.iconFont.variableAxes
            font.pixelSize: root.settings.iconSize
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: !root.bar.vertical && text !== ""
            text: root.barText
            textFormat: Text.PlainText
            color: root.settings.textColor
            font: root.settings.font
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.togglePopup()
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: "Komorebi"
        width: root.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: root
        font: root.settings.popupFont
        theme: root.theme
        backdropItem: surface
        pinned: root.stayOpen
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: root.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: root.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            if (visible)
                return
            reveal = 0
            root.stayOpen = false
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
            transformOrigin: root.edge === "bottom" ? Item.Bottom : root.edge === "left" ? Item.Left
                : root.edge === "right" ? Item.Right : Item.Top
            clip: true

            ColumnLayout {
                id: popupContent

                width: parent.width
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 12
                    Layout.topMargin: 12
                    Layout.bottomMargin: 10
                    spacing: 4
                    enabled: !(root.pending && komorebic.running)

                    ColumnLayout {
                        spacing: 0

                        Text {
                            Layout.fillWidth: true
                            text: popup.title
                            textFormat: Text.PlainText
                            font: root.settings.popupTitleFont
                            color: root.settings.popupTextColor
                        }

                        Text {
                            objectName: "state"
                            Layout.fillWidth: true
                            text: root.error || root.stateText
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            font: root.settings.popupFont
                            color: root.error ? root.settings.popupErrorColor : root.settings.popupSecondaryTextColor
                        }
                    }

                    IconButton {
                        objectName: "pause"
                        enabled: root.connected
                        glyph: komorebi.paused ? root.settings.icons.resume : root.settings.icons.pause
                        text: komorebi.paused ? qsTr("Resume") : qsTr("Pause")
                        onClicked: root.run([["toggle-pause"]])
                    }

                    IconButton {
                        objectName: "reload"
                        enabled: root.connected
                        glyph: root.settings.icons.reload
                        text: qsTr("Reload")
                        onClicked: root.reload()
                    }

                    IconButton {
                        objectName: "power"
                        glyph: root.connected ? root.settings.icons.stop : root.settings.icons.start
                        text: root.connected ? qsTr("Stop") : qsTr("Start")
                        onClicked: root.connected ? root.stop() : root.start()
                    }
                }

                LoadingLine {
                    Layout.fillWidth: true
                    running: root.pending !== ""
                    trackColor: root.settings.popupDividerColor
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.margins: 12
                    enabled: root.online && root.workspace !== null && !root.pending
                    columns: 3
                    columnSpacing: 4
                    rowSpacing: 4

                    Repeater {
                        model: root.settings.layouts.filter(name => name in root.layoutInfo)

                        delegate: LayoutButton {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: root.settings.popupDividerColor
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: 12
                    enabled: root.online && root.workspace !== null && !root.pending
                    spacing: 4

                    ToggleButton {
                        objectName: "tiling"
                        text: qsTr("Tiling")
                        active: root.workspace?.tile ?? false
                        onClicked: root.runAndStay(["workspace-tiling", ...root.target, active ? "disable" : "enable"])
                    }

                    ToggleButton {
                        objectName: "monocle"
                        enabled: root.canExpand
                        text: qsTr("Monocle")
                        active: root.workspace?.monocle ?? false
                        onClicked: root.runOnWindow("toggle-monocle")
                    }

                    ToggleButton {
                        objectName: "float"
                        enabled: root.frontWindow !== 0
                        text: qsTr("Float")
                        active: root.frontWindowFloats
                        onClicked: root.runOnWindow("toggle-float")
                    }

                    ToggleButton {
                        objectName: "maximize"
                        enabled: root.canExpand
                        text: qsTr("Maximize")
                        active: root.workspace?.maximized ?? false
                        onClicked: root.runOnWindow("toggle-maximize")
                    }
                }
            }
        }
    }
}
