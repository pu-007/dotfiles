pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "displays-logic.js" as Logic

// Displays: the display layout and settings, from the bar. A left click opens a popup with the layouts (Extended,
// Mirrored, each monitor alone) and each monitor's brightness, contrast and display settings; a right click swaps
// between two layouts chosen in Prefs. DisplaysState reads the layout and runs the changes through displays.ps1, and
// runs yasbc reload after Make main display. README.md has the details
Item {
    id: root

    component Icons: QtObject {
        property string extend
        property string clone
        property string single
        property string unknown
        property string swap
        property string brightness
        property string contrast
        property string chevronClosed
        property string chevronOpen
    }

    // Every option a user may change, with its default. Colors and fonts come from the theme
    component Settings: QtObject {
        required property Theme theme

        property string title: qsTr("Displays")
        property bool tooltip: true
        // Keys that open the popup, such as "alt+shift+d"; "" for none
        property string hotkey: ""
        property color textColor: theme.colors.text
        // The bar icon's color while an error shows
        property color warningColor: theme.colors.warning
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        // The bar's layout icons are drawn (LayoutIcon.qml) while these four are ""; set a glyph to use it instead
        readonly property Icons icons: Icons {
            extend: ""
            clone: ""
            single: ""
            unknown: ""
            swap: "\ue8ab"
            brightness: "\ue706"
            contrast: "\ue793"
            chevronClosed: "\ue76c"
            chevronOpen: "\ue70d"
        }
        property int popupWidth: 360
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupHoverColor: theme.colors.hover
        property color tileColor: theme.colors.card
        property color tileCurrentColor: theme.colors.accent
        property color tileCurrentTextColor: theme.colors.textOnAccent
        property color cardColor: theme.colors.card
        property color cardBorderColor: theme.colors.cardBorder
        property color errorColor: theme.colors.critical
        property real itemRadius: 6
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupNameFont
        popupNameFont.family: theme.popup.font.family
        popupNameFont.pixelSize: 13
        popupNameFont.weight: 600
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
        property int popupIconSize: 16
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }
    readonly property string edge: bar.edge

    // This widget's section of the config's settings file, read through PrefsReader so it applies on a bar without
    // Prefs too. Prefs calls prefsReload() after each Apply
    readonly property string prefsId: "avodahrwx.displays"
    readonly property PrefsReader stored: PrefsReader {
        addon: root.prefsId
    }
    readonly property var prefsValues: stored.values

    // Prefs calls this after it saves the settings file
    function prefsReload() {
        stored.reload()
    }
    // The right click's pair, as the Prefs panel shows it
    readonly property string prefsTitle: qsTr("Displays")
    readonly property var prefsItems: Logic.prefsItems(displayState)
    // A click opens a popup, so the Taboret layout highlights it while the pointer is over it
    readonly property bool hoverHighlight: true

    // The state with the names you gave your monitors, which a right click on a monitor's tile or name changes
    readonly property var displayState: Logic.withAliases(DisplaysState.state, DisplaysState.aliases)
    readonly property var monitors: Logic.monitorsOf(displayState)
    // The monitor cards' model: their ids, replaced only when monitors come or go. Each card reads its monitor from
    // the state by id, so a new read of the state (each second while a change waits for Keep) updates the cards in
    // place instead of destroying and rebuilding them, with their sliders and drop-downs
    property var cardIds: []
    onMonitorsChanged: {
        const ids = monitors.map(monitor => monitor.id)
        if (ids.join("
") !== cardIds.join("
"))
            cardIds = ids
    }
    readonly property int activeCount: Logic.activeMonitors(displayState).length
    // The id of the monitor whose card shows the rename field, or ""
    property string renaming: ""
    readonly property var tiles: Logic.tiles(displayState)
    readonly property string currentLayout: Logic.current(displayState)
    readonly property var swapPair: Logic.swapPair(displayState, prefsValues.swapFirst, prefsValues.swapSecond)
    readonly property var swap: Logic.swapTarget(displayState, prefsValues.swapFirst, prefsValues.swapSecond)
    readonly property string glyph: Logic.iconFor(displayState, settings.icons, DisplaysState.error)
    readonly property color iconColor: DisplaysState.error !== "" ? settings.warningColor : settings.textColor

    // Next to the widget on the bar's side away from the screen edge, kept on the screen
    function placePopup() {
        const start = mapToGlobal(0, 0)
        const gap = settings.popupGap
        let px = edge === "left" ? start.x + width + gap
            : edge === "right" ? start.x - popup.width - gap : start.x + (width - popup.width) / 2
        let py = edge === "top" ? start.y + height + gap
            : edge === "bottom" ? start.y - popup.height - gap : start.y + (height - popup.height) / 2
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
        DisplaysState.refresh()
        placePopup()
        popup.open()
    }

    // Opens the rename field in the monitor's card, which takes the keyboard
    function startRename(id: string) {
        renaming = id
    }

    // Shift+F10 or the Menu key, Windows' keys for what a right click does
    function isMenuKey(event: var): bool {
        return event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier))
    }

    function choose(layout: string) {
        if (DisplaysState.canChange && layout !== currentLayout)
            DisplaysState.apply(layout)
    }

    function swapLayouts() {
        if (DisplaysState.canChange)
            DisplaysState.apply(swap.layout)
    }

    // The main display sits at 0,0 in Windows' desktop, so this is the bar on the main display
    readonly property bool onMainScreen: root.Screen.virtualX === 0 && root.Screen.virtualY === 0

    // A change waiting for Keep opens the popup on the main display's bar, so Keep and Revert are in front of the user,
    // even when the change closed the popup or rebuilt the bar
    function showPending() {
        const pending = DisplaysState.pending
        if (pending === null || pending.deadline === DisplaysState.shownDeadline || !onMainScreen)
            return
        // Once per change, even when a popup is already showing it, so closing the popup (Esc, the bar icon) holds
        // while the same change is read each second
        DisplaysState.shownDeadline = pending.deadline
        DisplaysState.error = ""
        if (DisplaysState.openPopups > 0 || !root.Window.window?.visible)
            return
        placePopup()
        popup.open()
    }

    Connections {
        target: DisplaysState
        function onPendingChanged() { root.showPending() }
    }

    implicitWidth: glyph !== "" ? icon.implicitWidth : drawn.implicitWidth
    // The icon font's line height either way, so the bar keeps its height whichever icon shows
    implicitHeight: icon.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: Logic.layoutName(displayState)
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    // Whether this widget's popup is counted in DisplaysState.openPopups
    property bool counted: false
    function setCounted(open: bool) {
        if (open === counted)
            return
        counted = open
        DisplaysState.openPopups += open ? 1 : -1
    }

    // The popup is a separate window, so hide it when the widget is destroyed, and stop counting it
    Component.onDestruction: {
        popup.hide()
        setCounted(false)
    }
    Component.onCompleted: Qt.callLater(root.showPending)

    DisplayBrightness {
        id: screenLevels

        window: root.Window.window
    }

    Hotkey {
        keys: root.settings.hotkey
        onActivated: root.togglePopup()
    }

    // Hides the popup with the bar, and keeps it next to the widget when the bar moves or the popup grows
    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (!root.Window.window?.visible)
                popup.hide()
            else
                Qt.callLater(root.showPending)
        }
        function onXChanged() { if (popup.visible) root.placePopup() }
        function onYChanged() { if (popup.visible) root.placePopup() }
    }

    Connections {
        target: popup
        function onHeightChanged() { if (popup.visible) root.placePopup() }
    }

    Text {
        id: icon

        anchors.centerIn: parent
        visible: root.glyph !== ""
        text: root.glyph
        textFormat: Text.PlainText
        color: root.iconColor
        font.family: root.settings.iconFont.family
        font.weight: root.settings.iconFont.weight
        font.variableAxes: root.settings.iconFont.variableAxes
        font.pixelSize: root.settings.iconSize
    }

    LayoutIcon {
        id: drawn

        anchors.centerIn: parent
        visible: root.glyph === ""
        shape: Logic.iconShape(root.displayState, DisplaysState.error)
        color: root.iconColor
        size: root.settings.iconSize
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.swapLayouts()
            else
                root.togglePopup()
        }
    }

    // A brightness or contrast slider with its glyph and value, as in YASB's Brightness widget
    component LevelRow: RowLayout {
        id: level

        property string glyph
        property string name
        property int value: -1

        signal moved(int value)

        Layout.fillWidth: true
        spacing: 8

        Text {
            Layout.preferredWidth: 20
            horizontalAlignment: Text.AlignHCenter
            text: level.glyph
            textFormat: Text.PlainText
            color: root.settings.popupTextColor
            opacity: 0.75
            font.family: root.settings.popupIconFont.family
            font.weight: root.settings.popupIconFont.weight
            font.variableAxes: root.settings.popupIconFont.variableAxes
            font.pixelSize: root.settings.popupIconSize
        }

        Slider {
            Layout.fillWidth: true
            from: 0
            to: 100
            value: Math.max(0, level.value)
            enabled: level.value >= 0
            onMoved: level.moved(Math.round(value))
            Accessible.name: level.name
        }

        Text {
            Layout.preferredWidth: 28
            horizontalAlignment: Text.AlignRight
            text: level.value >= 0 ? level.value : ""
            textFormat: Text.PlainText
            color: root.settings.popupTextColor
            font: root.settings.popupFont
        }
    }

    // A small heading over a part of the popup
    component SectionLabel: Text {
        Layout.fillWidth: true
        Layout.leftMargin: 16
        Layout.rightMargin: 16
        Layout.topMargin: 12
        textFormat: Text.PlainText
        color: root.settings.popupSecondaryTextColor
        font: root.settings.popupSmallFont
    }

    // The name of a setting in a monitor card's Display settings
    component SettingName: Text {
        Layout.preferredWidth: 104
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: root.settings.popupSecondaryTextColor
        font: root.settings.popupFont
    }

    // A drop-down of a Display settings section. Its list is a window of its own, so it can reach past the popup;
    // it's raised above the popup each time it opens, as YASB's own popup windows can come back on top of it after
    // being shown again
    component SettingBox: ComboBox {
        id: box

        Layout.fillWidth: true
        popup.popupType: Popup.Window
        font: root.settings.popupFont
        popup.onAboutToShow: box.popup.contentItem.Window.window?.raise()
        popup.onOpened: Qt.callLater(() => box.popup.contentItem.Window.window?.raise())
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: root.settings.title
        width: root.settings.popupWidth
        height: popupContent.implicitHeight
        anchor: root
        font: root.settings.popupFont
        theme: root.theme
        // Stays open while a change runs or waits for Keep, so a click elsewhere doesn't hide the countdown
        pinned: !DisplaysState.canChange
        backdropItem: surface
        enter: NumberAnimation { target: popup; property: "reveal"; to: 1; duration: root.settings.popupOpenDuration; easing.type: Easing.OutCubic }
        exit: NumberAnimation { target: popup; property: "reveal"; to: 0; duration: root.settings.popupCloseDuration; easing.type: Easing.InCubic }
        onVisibleChanged: {
            root.setCounted(visible)
            if (!visible) {
                reveal = 0
                root.renaming = ""
            }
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

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 12
                    Layout.bottomMargin: 10
                    text: root.settings.title
                    textFormat: Text.PlainText
                    color: root.settings.popupTextColor
                    font: root.settings.popupTitleFont
                }

                // The header's bottom line, which the loading bar runs along while the helper runs
                LoadingLine {
                    Layout.fillWidth: true
                    running: DisplaysState.busy
                    trackColor: root.settings.popupDividerColor
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 10
                    visible: DisplaysState.error !== ""
                    text: DisplaysState.error
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: root.settings.errorColor
                    font: root.settings.popupSmallFont
                }

                Text {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 10
                    visible: root.displayState === null && DisplaysState.error === ""
                    text: qsTr("Reading the displays...")
                    textFormat: Text.PlainText
                    color: root.settings.popupSecondaryTextColor
                    font: root.settings.popupSmallFont
                }

                SectionLabel {
                    visible: root.tiles.length > 0
                    text: qsTr("Layout")
                }

                GridLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    Layout.rightMargin: 12
                    Layout.topMargin: 6
                    visible: root.tiles.length > 0
                    // Two monitors' four tiles in one row; more in rows of three
                    columns: root.tiles.length <= 4 ? Math.max(1, root.tiles.length) : 3
                    columnSpacing: 6
                    rowSpacing: 6

                    Repeater {
                        model: root.tiles

                        delegate: Rectangle {
                            id: tile

                            required property var modelData
                            readonly property bool current: modelData.value === root.currentLayout
                            readonly property bool inPair: modelData.value === root.swapPair.first
                                || modelData.value === root.swapPair.second
                            readonly property color inkColor: current ? root.settings.tileCurrentTextColor
                                : root.settings.popupTextColor

                            Layout.fillWidth: true
                            // Equal columns, whatever the labels' widths
                            Layout.preferredWidth: 1
                            implicitHeight: 64
                            radius: root.settings.itemRadius
                            color: current ? root.settings.tileCurrentColor
                                : tileArea.containsMouse || activeFocus
                                    ? Qt.tint(root.settings.tileColor, root.settings.popupHoverColor)
                                : root.settings.tileColor
                            // A ring while the keyboard is on it, which shows on the current layout's filled tile too
                            border.width: activeFocus ? 2 : 0
                            border.color: root.settings.popupTextColor
                            // While a change waits for Keep, the other layouts can't be chosen: disabled, so screen
                            // readers say so, and faded
                            enabled: DisplaysState.canChange || current
                            opacity: enabled ? 1 : 0.6
                            Accessible.role: Accessible.Button
                            // The whole name: the tile has room only for a number or a short alias
                            Accessible.name: modelData.title
                            Accessible.description: modelData.monitor ? qsTr("Shift+F10 renames the monitor") : ""
                            // A monitor's tile says how to give the monitor your own name
                            ToolTip.text: modelData.monitor ? modelData.title + "\n" + qsTr("Right-click to rename")
                                : modelData.title
                            ToolTip.visible: tileArea.containsMouse
                            ToolTip.delay: 500
                            Accessible.onPressAction: root.choose(modelData.value)
                            activeFocusOnTab: true
                            Keys.onReturnPressed: root.choose(modelData.value)
                            Keys.onSpacePressed: root.choose(modelData.value)
                            Keys.onPressed: event => {
                                if (modelData.monitor && root.isMenuKey(event)) {
                                    root.startRename(modelData.monitor)
                                    event.accepted = true
                                }
                            }

                            // A small drawing of the monitors, the ones this layout turns on lit
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                anchors.topMargin: 12
                                spacing: 3

                                Repeater {
                                    model: tile.modelData.screens

                                    delegate: Rectangle {
                                        required property bool modelData

                                        width: 14
                                        height: 10
                                        radius: 2
                                        color: "transparent"
                                        border.width: 1.5
                                        border.color: tile.inkColor
                                        opacity: modelData ? 1 : 0.3
                                    }
                                }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.bottom: parent.bottom
                                anchors.margins: 6
                                anchors.bottomMargin: 8
                                horizontalAlignment: Text.AlignHCenter
                                text: tile.modelData.label
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: tile.inkColor
                                font: root.settings.popupSmallFont
                            }

                            // Marks the two layouts the right click swaps between
                            Text {
                                anchors.top: parent.top
                                anchors.right: parent.right
                                anchors.margins: 5
                                visible: tile.inPair
                                text: root.settings.icons.swap
                                textFormat: Text.PlainText
                                color: tile.inkColor
                                opacity: 0.8
                                font.family: root.settings.popupIconFont.family
                                font.weight: root.settings.popupIconFont.weight
                                font.variableAxes: root.settings.popupIconFont.variableAxes
                                font.pixelSize: 10
                            }

                            MouseArea {
                                id: tileArea

                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: DisplaysState.canChange
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    if (mouse.button === Qt.RightButton) {
                                        if (tile.modelData.monitor)
                                            root.startRename(tile.modelData.monitor)
                                    } else {
                                        root.choose(tile.modelData.value)
                                    }
                                }
                            }
                        }
                    }
                }

                SectionLabel {
                    visible: root.monitors.length > 0
                    text: qsTr("Monitors")
                }

                Repeater {
                    model: root.cardIds

                    delegate: Rectangle {
                        id: card

                        // The monitor's id, from cardIds
                        required property string modelData
                        // The monitor, from the latest state
                        readonly property var monitor: Logic.find(root.displayState, modelData)
                            ?? { id: modelData, name: "", active: false, hmonitor: 0 }

                        Layout.fillWidth: true
                        Layout.leftMargin: 12
                        Layout.rightMargin: 12
                        Layout.topMargin: 6
                        implicitHeight: cardContent.implicitHeight + 20
                        radius: root.settings.itemRadius
                        // A monitor that's off has only an outline, and its name in the secondary text color: still
                        // readable, but plainly the lesser card. Fading the whole card made its text too faint
                        color: monitor.active ? root.settings.cardColor : "transparent"
                        border.width: 1
                        border.color: root.settings.cardBorderColor

                        ColumnLayout {
                            id: cardContent

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 10
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 0

                                    // The monitor's name, or the name you gave it with Windows' name after it in
                                    // brackets, so you can still tell which model it is
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Text {
                                            id: cardName

                                            // The name takes the room it needs, rounded up, as a width a fraction short
                                            // of the text, which display scaling gives, cuts it off; the model gets what's
                                            // left, so it's cut first
                                            Layout.preferredWidth: Math.ceil(implicitWidth)
                                            Layout.maximumWidth: Math.ceil(implicitWidth)
                                            text: Logic.displayName(root.displayState, card.monitor)
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: card.monitor.active ? root.settings.popupTextColor
                                                : root.settings.popupSecondaryTextColor
                                            font: root.settings.popupNameFont
                                            // What the number means, and how to rename the monitor
                                            ToolTip.text: Logic.cardTip(root.displayState, card.monitor)
                                            ToolTip.visible: nameHover.hovered
                                            ToolTip.delay: 800
                                            activeFocusOnTab: true
                                            Accessible.role: Accessible.Button
                                            Accessible.name: qsTr("Rename %1").arg(text)
                                            Accessible.onPressAction: root.startRename(card.modelData)
                                            Keys.onReturnPressed: root.startRename(card.modelData)
                                            Keys.onSpacePressed: root.startRename(card.modelData)
                                            Keys.onPressed: event => {
                                                if (root.isMenuKey(event)) {
                                                    root.startRename(card.modelData)
                                                    event.accepted = true
                                                }
                                            }

                                            HoverHandler {
                                                id: nameHover
                                            }

                                            // A line under the name while the keyboard is on it, as the name is a button
                                            // that renames the monitor
                                            Rectangle {
                                                anchors.left: parent.left
                                                anchors.bottom: parent.bottom
                                                width: Math.min(parent.width, parent.contentWidth)
                                                height: 1.5
                                                visible: parent.activeFocus
                                                color: parent.color
                                            }

                                            TapHandler {
                                                acceptedButtons: Qt.RightButton
                                                onTapped: root.startRename(card.modelData)
                                            }
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            Layout.preferredWidth: 0
                                            visible: (card.monitor.alias ?? "") !== ""
                                            text: "(" + card.monitor.name + ")"
                                            textFormat: Text.PlainText
                                            elide: Text.ElideRight
                                            color: root.settings.popupSecondaryTextColor
                                            font: root.settings.popupFont
                                        }
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: Logic.subtitle(root.displayState, card.monitor)
                                        textFormat: Text.PlainText
                                        elide: Text.ElideRight
                                        color: root.settings.popupSecondaryTextColor
                                        font: root.settings.popupSmallFont
                                    }
                                }

                                // Any combination of monitors, from three monitors up; the last one on stays on
                                Switch {
                                    id: monitorSwitch

                                    visible: root.monitors.length >= 3
                                    checked: card.monitor.active
                                    enabled: DisplaysState.canChange && !(card.monitor.active && root.activeCount <= 1)
                                    Accessible.name: qsTr("Use %1").arg(card.monitor.name)
                                    onToggled: {
                                        DisplaysState.apply(Logic.customLayout(root.displayState, card.monitor.id,
                                            monitorSwitch.checked))
                                        // The state the helper reads back decides, not the click
                                        monitorSwitch.checked = Qt.binding(() => card.monitor.active)
                                    }
                                }
                            }

                            // Your own name for the monitor, opened by a right click on its tile or name. Enter saves,
                            // Escape puts the field away without closing the popup
                            ColumnLayout {
                                id: renameRow

                                readonly property bool open: root.renaming === card.modelData

                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                visible: open
                                spacing: 6
                                onOpenChanged: {
                                    if (open) {
                                        renameField.text = card.monitor.alias ?? ""
                                        renameField.selectAll()
                                        Qt.callLater(() => renameField.forceActiveFocus())
                                    }
                                }

                                function save() {
                                    DisplaysState.rename(card.modelData, renameField.text)
                                    root.renaming = ""
                                    cardName.forceActiveFocus()
                                }

                                function cancel() {
                                    root.renaming = ""
                                    cardName.forceActiveFocus()
                                }

                                TextField {
                                    id: renameField

                                    Layout.fillWidth: true
                                    font: root.settings.popupFont
                                    // Empty gives the monitor Windows' name back
                                    placeholderText: card.monitor.name
                                    // Room for the name on a layout tile, as "Desk only"
                                    maximumLength: 20
                                    // No cut, copy and paste menu: Windows' message for the right click that opened the
                                    // field can reach the field once it has the keyboard, and open that menu. The
                                    // shortcuts still work
                                    ContextMenu.menu: null
                                    Accessible.name: qsTr("New name for %1").arg(card.monitor.name)
                                    onAccepted: renameRow.save()
                                    // Escape belongs to the field while it has the keyboard, not to the popup's
                                    // shortcut that closes the popup
                                    Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape
                                    Keys.onEscapePressed: renameRow.cancel()
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignRight
                                    spacing: 8

                                    Button {
                                        visible: (card.monitor.alias ?? "") !== ""
                                        text: qsTr("Use Windows' name")
                                        font: root.settings.popupFont
                                        onClicked: {
                                            renameField.text = ""
                                            renameRow.save()
                                        }
                                    }

                                    Button {
                                        text: qsTr("Cancel")
                                        font: root.settings.popupFont
                                        onClicked: renameRow.cancel()
                                    }

                                    Button {
                                        text: qsTr("Save")
                                        highlighted: true
                                        font: root.settings.popupFont
                                        onClicked: renameRow.save()
                                    }
                                }
                            }

                            // The sliders come from YASB's DisplayBrightness, matched by the monitor's Windows
                            // handle, not its name. A monitor that's off, or that DDC/CI can't reach, has none
                            Repeater {
                                model: screenLevels.displays

                                delegate: ColumnLayout {
                                    id: levels

                                    required property int monitor
                                    required property string name
                                    required property int brightness
                                    required property int contrast

                                    Layout.fillWidth: true
                                    Layout.topMargin: 4
                                    visible: card.monitor.active && card.monitor.hmonitor !== 0 && monitor === card.monitor.hmonitor
                                    spacing: 0

                                    LevelRow {
                                        glyph: root.settings.icons.brightness
                                        name: qsTr("Brightness of %1").arg(levels.name)
                                        value: levels.brightness
                                        onMoved: value => screenLevels.setDisplayBrightness(levels.monitor, value)
                                    }

                                    LevelRow {
                                        visible: levels.contrast >= 0
                                        glyph: root.settings.icons.contrast
                                        name: qsTr("Contrast of %1").arg(levels.name)
                                        value: levels.contrast
                                        onMoved: value => screenLevels.setDisplayContrast(levels.monitor, value)
                                    }
                                }
                            }

                            // Resolution, refresh rate, HDR, orientation and the main display, for a monitor that's on
                            DisplaysSection {
                                id: settingsSection

                                // From the state itself: the Repeater's modelData turns nested arrays into Qt
                                // sequences that aren't JS arrays, so the mode and rate lists would read as empty
                                readonly property var display: Logic.displayOf(root.displayState, card.monitor.id)
                                readonly property var controls: Logic.controlsFor(card.monitor)
                                readonly property bool waiting: DisplaysState.pending !== null
                                    && DisplaysState.pending.id === card.monitor.id
                                readonly property var table: Logic.modeTable(display)
                                readonly property int resolutionIndex: table.findIndex(entry =>
                                    entry.width === display?.width && entry.height === display?.height)
                                readonly property var resolution: resolutionIndex >= 0 ? table[resolutionIndex] : null
                                readonly property var rates: resolution ? resolution.rates : []

                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                visible: controls.settings && !waiting
                                enabled: DisplaysState.canChange
                                title: qsTr("Display settings")
                                open: DisplaysState.openSections[card.monitor.id] === true
                                textColor: root.settings.popupTextColor
                                hoverColor: root.settings.popupHoverColor
                                font: root.settings.popupFont
                                iconFont: root.settings.popupIconFont
                                chevronClosed: root.settings.icons.chevronClosed
                                chevronOpen: root.settings.icons.chevronOpen
                                onToggled: DisplaysState.setSectionOpen(card.monitor.id, !open)

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    SettingName {
                                        text: qsTr("Resolution")
                                    }

                                    SettingBox {
                                        id: resolutionBox

                                        model: settingsSection.table
                                        textRole: "label"
                                        currentIndex: settingsSection.resolutionIndex
                                        Accessible.name: qsTr("Resolution of %1").arg(card.monitor.name)
                                        onActivated: index => {
                                            const entry = settingsSection.table[index]
                                            const rate = Logic.rateFor(entry, settingsSection.display.rate)
                                            if (entry.width !== settingsSection.display.width
                                                    || entry.height !== settingsSection.display.height)
                                                DisplaysState.setMode(card.monitor.id, entry.width, entry.height, rate,
                                                    Logic.modeLabel(entry.width, entry.height, rate, entry.rates))
                                            // The state the helper reads back decides, not the click
                                            resolutionBox.currentIndex = Qt.binding(() => settingsSection.resolutionIndex)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    SettingName {
                                        text: qsTr("Refresh rate")
                                    }

                                    SettingBox {
                                        id: rateBox

                                        model: settingsSection.rates.map(rate => Logic.rateLabel(rate, settingsSection.rates))
                                        currentIndex: settingsSection.rates.indexOf(settingsSection.display?.rate ?? 0)
                                        Accessible.name: qsTr("Refresh rate of %1").arg(card.monitor.name)
                                        onActivated: index => {
                                            const rate = settingsSection.rates[index]
                                            const display = settingsSection.display
                                            if (rate !== display.rate)
                                                DisplaysState.setMode(card.monitor.id, display.width, display.height, rate,
                                                    Logic.modeLabel(display.width, display.height, rate, settingsSection.rates))
                                            rateBox.currentIndex = Qt.binding(() =>
                                                settingsSection.rates.indexOf(settingsSection.display?.rate ?? 0))
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    visible: settingsSection.controls.hdr
                                    spacing: 8

                                    SettingName {
                                        Layout.fillWidth: true
                                        text: qsTr("HDR")
                                    }

                                    Switch {
                                        id: hdrSwitch

                                        checked: settingsSection.display?.hdrOn === true
                                        Accessible.name: qsTr("HDR on %1").arg(card.monitor.name)
                                        onToggled: {
                                            DisplaysState.setHdr(card.monitor.id, hdrSwitch.checked, card.monitor.name)
                                            hdrSwitch.checked = Qt.binding(() => settingsSection.display?.hdrOn === true)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8

                                    SettingName {
                                        text: qsTr("Orientation")
                                    }

                                    SettingBox {
                                        id: orientationBox

                                        readonly property var choices: Logic.orientations()

                                        model: choices
                                        textRole: "label"
                                        currentIndex: choices.findIndex(choice =>
                                            choice.value === (settingsSection.display?.rotation ?? 0))
                                        Accessible.name: qsTr("Orientation of %1").arg(card.monitor.name)
                                        onActivated: index => {
                                            const choice = orientationBox.choices[index]
                                            if (choice.value !== settingsSection.display.rotation)
                                                DisplaysState.setRotation(card.monitor.id, choice.value, choice.label)
                                            orientationBox.currentIndex = Qt.binding(() => orientationBox.choices.findIndex(
                                                entry => entry.value === (settingsSection.display?.rotation ?? 0)))
                                        }
                                    }
                                }

                                Button {
                                    Layout.alignment: Qt.AlignRight
                                    visible: settingsSection.controls.makeMain
                                    text: qsTr("Make main display")
                                    font: root.settings.popupFont
                                    onClicked: DisplaysState.makeMain(card.monitor.id, card.monitor.name)
                                }
                            }

                            // In place of the section while this monitor's change waits: Keep, or Revert counting down
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.topMargin: 6
                                visible: settingsSection.waiting
                                spacing: 6

                                Text {
                                    Layout.fillWidth: true
                                    text: qsTr("Keep these display settings?")
                                    textFormat: Text.PlainText
                                    wrapMode: Text.Wrap
                                    color: root.settings.popupTextColor
                                    font: root.settings.popupNameFont
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: DisplaysState.pending?.label ?? ""
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                    color: root.settings.popupSecondaryTextColor
                                    font: root.settings.popupSmallFont
                                }

                                RowLayout {
                                    Layout.alignment: Qt.AlignRight
                                    spacing: 8

                                    Button {
                                        text: qsTr("Keep")
                                        highlighted: true
                                        font: root.settings.popupFont
                                        onClicked: DisplaysState.keep()
                                    }

                                    Button {
                                        text: qsTr("Revert (%1)").arg(DisplaysState.countdown.seconds)
                                        font: root.settings.popupFont
                                        onClicked: DisplaysState.revert()
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    implicitHeight: 12
                }
            }
        }
    }

    DisplaysTooltip {
        bar: root.bar
        text: root.settings.tooltip ? Logic.tooltip(root.displayState, root.swap) : ""
    }
}
