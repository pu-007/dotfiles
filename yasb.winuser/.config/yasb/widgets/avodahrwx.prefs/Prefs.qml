pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "prefs-logic.js" as Logic

// Prefs: a small panel of settings for the whole config, such as the theme's flavor, accent and bar border. The config
// keeps them in one file, <config id>.json in Prefs' data folder, %LOCALAPPDATA%\YASB\data\avodahrwx.prefs, with a
// section for each addon. The entries are the author's list in a settings copy, then those the theme, layout and
// widgets on the bars offer through their prefsItems. Prefs hands each addon on its bar its section, in the addon's
// prefsValues, when the bar starts and after each Apply; an addon that reads the file itself gets its prefsReload()
// called instead. An addon that keeps its own settings shows them in its prefsValues and gets its changes through its
// prefsSave(), and has no section in the file. An addon with none of these takes a change when YASB next loads it,
// which the Reload YASB button does. Closing the panel with changes
// not applied asks whether to apply or discard them. DEVELOPERS.md has the details.
Item {
    id: root

    component Settings: QtObject {
        required property Theme theme
        readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property

        // The panel's header, and the text shown when the pointer rests on the button
        property string title: qsTr("Settings")
        property string tooltip: title
        // The author's entries, each { label, addon, key, type, default } and more, as DEVELOPERS.md describes
        property var items: []
        // Whether the entries the addons on the bars offer follow the author's
        property bool gather: true
        // The id in the config folder's manifest.json, or "config"
        readonly property string configId:
            Logic.configId(FileStore.exists("manifest.json") ? FileStore.read("manifest.json") : "")
        readonly property DataFolder dataFolder: DataFolder {}
        // The config's settings file, in Prefs' data folder and named after the config id
        property string settingsFile: dataFolder.file(configId + ".json")
        // Segoe Fluent's "more" dots, turned upright
        property string icon: "\ue712"
        property real iconRotation: 90
        // How wide the button is on the bar. 6 suits the thin upright dots; give a wider icon more, such as its
        // iconSize. Fonts don't report a glyph's drawn width reliably, so it isn't measured
        property int buttonWidth: 6
        // Room past the button on each side that takes clicks too, so a thin button is easy to hit. Keep it at most
        // half the space between widgets, or it reaches the next one
        property int clickMargin: 4
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        property color textColor: theme.colors.textSecondary
        property int rowSpacing: purr?.rowSpacing ?? 8
        property int popupPadding: purr?.popupPadding ?? 12
        property int popupWidth: 340
        property int swatchSize: 20
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property color criticalColor: theme.colors.critical
        property color popupHoverColor: theme.colors.hover
        // A section header's resting fill, a faint band that sets it off from the rows; never the accent, which marks
        // changes
        property color popupSectionColor: Qt.alpha(theme.colors.text, 0.06)
        // A row's label while it holds a change that Apply will save
        // The mark beside a setting that holds a change Apply will save. Its label stays in the text color, in bold
        property color popupChangedColor: theme.colors.accent
        // The count of a section's changed rows on its header
        property color badgeColor: theme.colors.accent
        property color badgeTextColor: theme.colors.textOnAccent
        // The chevrons of closed and open sections, from Segoe Fluent Icons
        property string chevronClosed: "\ue76c"
        property string chevronOpen: "\ue70d"
        // The heading's button that closes every section
        property string collapseAll: "\uf165"
        // A dropdown's list, like YASB's menus. The style would draw it light or dark by Windows' mode instead
        property color dropdownColor: theme.menu.background
        property color dropdownBorderColor: theme.menu.border
        property real dropdownRadius: theme.menu.radius
        property real popupRadius: theme.popup.radius
        property real popupGap: theme.popup.gap
        property int popupOpenDuration: theme.popup.openDuration
        property int popupCloseDuration: theme.popup.closeDuration
        property font popupFont
        popupFont.family: theme.popup.font.family
        popupFont.pixelSize: 13
        property font popupStrongFont
        popupStrongFont.family: theme.popup.font.family
        popupStrongFont.pixelSize: 13
        popupStrongFont.weight: 600
        property font popupSmallFont
        popupSmallFont.family: theme.popup.font.family
        popupSmallFont.pixelSize: 12
        property font popupTitleFont
        popupTitleFont.family: theme.popup.font.family
        popupTitleFont.pixelSize: 16
        popupTitleFont.weight: 600
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property string edge: bar.edge
    readonly property bool shown: true
    // What the addons on the bars offer, as { addon, title, items, owner, values }, gathered when the panel opens
    property var offers: []
    readonly property var gathered: Logic.gatherItems(settings.items, settings.gather ? offers : [])
    // The values of the addons that keep their own settings, by addon: { ok, values, error }
    readonly property var owned: Logic.ownedSections(offers)
    readonly property var checkResult: Logic.checkEntries(gathered.items, gathered.names)
    readonly property var entries: checkResult.entries
    // The problems already in the log, so gathering again doesn't repeat them
    property var logged: ({})
    // The settings file as the panel last read it: { ok, values, error }
    property var file: ({ ok: true, values: {}, error: "" })
    readonly property string fileName: settings.settingsFile.split(/[\\/]/).pop()
    // Changes not applied yet: { entry id: value }
    property var pending: ({})
    readonly property int pendingCount: Object.keys(pending).length
    // A broken file or a failed save, shown in the footer
    property string message: ""
    // Whether the footer asks to apply or discard, after a try to close with changes pending
    property bool asking: false
    // Whether apply() is announcing its save, which this widget hears too
    property bool applying: false
    // Whether a saved section belongs to no addon that read it again, so only a reload brings it in
    property bool reloadNeeded: false
    // A glyph turned a quarter takes its width along the bar's height
    readonly property bool sideways: Math.abs(settings.iconRotation % 180) === 90

    function logProblems() {
        const next = Object.assign({}, logged)
        for (const problem of checkResult.problems) {
            if (!(problem in next))
                console.warn(`Prefs: ${problem}`)
            next[problem] = true
        }
        logged = next
    }

    // The theme, the layout and every item on this bar that keeps settings, which is any object with a prefsId
    function addonsOnBar(): var {
        const found = []
        const add = object => {
            if (object && typeof object.prefsId === "string" && object.prefsId !== ""
                    && found.indexOf(object) < 0)
                found.push(object)
        }
        const visit = item => {
            add(item)
            for (const child of item.children)
                visit(child)
        }
        add(root.theme)
        visit(root.bar)
        return found
    }

    function keepsOwnSettings(addon: var): bool {
        return typeof addon.prefsSave === "function"
    }

    // What the addons on this bar offer for the panel. An addon that keeps its own settings offers a copy of its values
    // too, even without entries of its own, so the author's entries for it show them
    function offersOnBar(): var {
        return addonsOnBar().filter(addon => Array.isArray(addon.prefsItems) || keepsOwnSettings(addon)).map(addon => ({
            addon: addon.prefsId,
            title: typeof addon.prefsTitle === "string" ? addon.prefsTitle : "",
            items: Array.isArray(addon.prefsItems) ? addon.prefsItems : [],
            owner: keepsOwnSettings(addon),
            values: keepsOwnSettings(addon) ? copyOf(addon.prefsValues) : undefined,
        }))
    }

    // A plain copy of an object, so a later change in the addon doesn't change what the panel holds
    function copyOf(value: var): var {
        return value !== null && typeof value === "object" && !Array.isArray(value) ? Object.assign({}, value) : value
    }

    // The offers from every bar with a copy of the widget. They're gathered even when the panel shows only the
    // author's entries, since the addons that keep their own settings bring their values with them
    function gatherOffers() {
        offers = PrefsBus.gather()
    }

    // An addon's title for messages: its prefsTitle, or its id
    function titleOf(addon: string): string {
        const offer = offers.find(offer => offer.addon === addon && offer.title !== "")
        return offer ? offer.title : addon
    }

    // The settings file's text and whether it exists. An existing file that can't be read has no text
    function readText(): var {
        const exists = FileStore.exists(settings.settingsFile)
        return { exists: exists, text: exists ? FileStore.read(settings.settingsFile) : "" }
    }

    // Reads the settings file, and notes in the footer when it, a section an entry needs, or the values of an addon
    // that keeps its own settings, are broken
    function readFile() {
        const read = readText()
        file = Logic.parseSettings(read.text, read.exists)
        const broken = []
        if (!file.ok)
            broken.push(qsTr("%1 %2: fix or delete it").arg(fileName).arg(file.error))
        const checked = {}
        for (const entry of entries) {
            if (entry.addon in checked)
                continue
            checked[entry.addon] = true
            const source = Logic.sourceOf(file, owned, entry.addon)
            if (entry.addon in owned) {
                if (!source.ok)
                    broken.push(qsTr("%1's settings can't be read").arg(titleOf(entry.addon)))
            } else if (file.ok && !source.ok) {
                broken.push(qsTr("%1 %2: fix or delete it").arg(fileName).arg(source.error))
            }
        }
        message = broken.join("\n")
    }

    function editable(entry: var): bool {
        return Logic.sourceOf(file, owned, entry.addon).ok
    }

    // The value in the file, or in the addon's own settings, or the default
    function savedValue(entry: var): var {
        const source = Logic.sourceOf(file, owned, entry.addon)
        return source.ok ? Logic.valueFor(entry, source.values) : entry.default
    }

    // The value the panel shows: a pending change, or the saved value
    function shownValue(entry: var): var {
        return entry.id in pending ? pending[entry.id] : savedValue(entry)
    }

    function setValue(entry: var, value: var) {
        const next = Object.assign({}, pending)
        if (value === savedValue(entry))
            delete next[entry.id]
        else
            next[entry.id] = value
        pending = next
        asking = false
    }

    function anyNotDefault(): bool {
        return entries.some(entry => editable(entry) && shownValue(entry) !== entry.default)
    }

    // Every entry back to its default, as pending changes
    function resetAll() {
        const next = {}
        for (const entry of entries) {
            if (editable(entry) && entry.default !== savedValue(entry))
                next[entry.id] = entry.default
        }
        pending = next
        asking = false
    }

    // Saves the pending changes: an addon that keeps its own settings through its prefsSave(), the rest in the file.
    // Then has every bar read them. False when something couldn't be saved; those changes stay pending, and the rest
    // are saved
    function apply(): bool {
        const bySection = Logic.changesBySection(entries, pending)
        if (Object.keys(bySection).length === 0)
            return true
        const split = Logic.splitChanges(bySection, owned)
        const problems = []
        const failed = []
        const saved = []

        const fileSections = Object.keys(split.file)
        if (fileSections.length > 0) {
            const read = readText()
            const merged = Logic.mergeSettings(read.text, read.exists, split.file)
            if (!merged.ok)
                problems.push(qsTr("%1 %2: fix or delete it").arg(fileName).arg(merged.error))
            else if (!FileStore.write(settings.settingsFile, merged.text))
                problems.push(qsTr("Couldn't save %1").arg(fileName))
            if (problems.length > 0)
                failed.push(...fileSections)
            else
                saved.push(...fileSections)
        }
        for (const addon in split.owned) {
            if (PrefsBus.save(addon, split.owned[addon])) {
                saved.push(addon)
            } else {
                failed.push(addon)
                problems.push(qsTr("Couldn't save %1's settings").arg(titleOf(addon)))
            }
        }

        const next = {}
        for (const entry of entries) {
            if (entry.id in pending && failed.indexOf(entry.addon) >= 0)
                next[entry.id] = pending[entry.id]
        }
        pending = next
        asking = false
        // The bars hand out the values from the file as it is now saved
        readFile()
        let covered = []
        applying = true
        try {
            covered = saved.length > 0 ? PrefsBus.announce(saved) : []
        } finally {
            applying = false
        }
        if (Logic.uncovered(saved, covered).length > 0)
            reloadNeeded = true
        // The addons' values and entries can follow what was saved, such as swatches in the flavor now in use. Read
        // again, so the footer checks the values the addons now hold
        gatherOffers()
        readFile()
        if (problems.length > 0) {
            message = [message, ...problems].filter(line => line !== "").join("\n")
            return false
        }
        return true
    }

    // Has the addon on this bar that keeps its own settings save these changes, when this bar holds it and no other
    // copy got there first
    function saveOnBar(addonId: string, changes: var) {
        if (PrefsBus.saveFound)
            return
        const addon = addonsOnBar().find(addon => addon.prefsId === addonId && keepsOwnSettings(addon))
        if (!addon)
            return
        let done = false
        try {
            done = addon.prefsSave(Object.assign({}, changes)) === true
        } catch (error) {
            console.warn(`Prefs: ${addonId}'s prefsSave() failed: ${error}`)
        }
        PrefsBus.reportSave(done)
    }

    // The addons on this bar whose sections were saved read them again. An addon that keeps its own settings already
    // has them
    function reloadBar(sections: var) {
        for (const addon of addonsOnBar()) {
            if (sections.indexOf(addon.prefsId) >= 0 && deliver(addon))
                PrefsBus.cover([addon.prefsId])
        }
    }

    // Gives an addon its section of the file. One that keeps its own settings saved them itself, and one that reads the
    // file itself reads it again, through its prefsReload(); any other with a prefsValues property gets the section's
    // values there. False for an addon that has none of these
    function deliver(addon: var): bool {
        if (keepsOwnSettings(addon))
            return true
        if (typeof addon.prefsReload === "function") {
            addon.prefsReload()
            return true
        }
        if (typeof addon.prefsValues !== "object")
            return false
        try {
            addon.prefsValues = Object.assign({}, Logic.sectionOf(file, addon.prefsId).values)
            return true
        } catch (error) {
            // A read-only prefsValues: the addon reads its settings some other way
            return false
        }
    }

    // When the bar starts: every addon on it that leaves the reading to Prefs gets its settings
    function deliverAll() {
        readFile()
        for (const addon of addonsOnBar()) {
            if (typeof addon.prefsReload !== "function" && !keepsOwnSettings(addon))
                deliver(addon)
        }
    }

    function applyAndClose() {
        if (apply() && !reloadNeeded)
            panel.close()
    }

    function discardAndClose() {
        pending = ({})
        asking = false
        panel.close()
    }

    // The button hides at once; onFailed in the Process brings it back when the reload can't start
    function reloadYasb() {
        reloadNeeded = false
        yasbc.start()
    }

    // Next to the widget on the bar's side away from the screen edge, kept on the screen
    function placePopup() {
        const start = mapToGlobal(0, 0)
        const gap = settings.popupGap
        let px = edge === "left" ? start.x + width + gap
            : edge === "right" ? start.x - panel.width - gap : start.x + (width - panel.width) / 2
        let py = edge === "top" ? start.y + height + gap
            : edge === "bottom" ? start.y - panel.height - gap : start.y + (height - panel.height) / 2
        const screen = root.Screen
        px = Math.max(screen.virtualX + 8, Math.min(px, screen.virtualX + screen.width - panel.width - 8))
        py = Math.max(screen.virtualY + 8,
            Math.min(py, screen.virtualY + screen.desktopAvailableHeight - panel.height - 8))
        panel.x = Math.round(px)
        panel.y = Math.round(py)
    }

    function togglePopup() {
        if (panel.visible) {
            panel.close()
            return
        }
        gatherOffers()
        readFile()
        pending = ({})
        asking = false
        placePopup()
        panel.open()
    }

    implicitWidth: settings.buttonWidth
    implicitHeight: sideways ? iconText.implicitWidth : iconText.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: settings.tooltip
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    Component.onCompleted: {
        logProblems()
        // After the rest of the bar is made, so the widgets in later slots are there too
        Qt.callLater(root.deliverAll)
    }
    // YASB swaps in a new theme when only the theme's file changed, and a new one starts on its defaults
    onThemeChanged: Qt.callLater(root.deliverAll)
    onCheckResultChanged: logProblems()
    // The panel is a separate window, so hide it when the widget is destroyed
    Component.onDestruction: panel.hide()

    Process {
        id: yasbc

        command: ["yasbc.exe", "reload"]
        onFailed: error => {
            root.reloadNeeded = true
            root.message = qsTr("Couldn't run yasbc reload")
        }
    }

    Connections {
        target: PrefsBus
        function onApplied(sections: var) {
            root.reloadBar(sections)
            // A panel open on another screen shows the saved values
            // The copy that applied already read the file
            if (panel.visible && !root.applying) {
                root.gatherOffers()
                root.readFile()
            }
        }
        function onGathering() {
            PrefsBus.contribute(root.offersOnBar())
        }
        function onSaving(addon: string, changes: var) {
            root.saveOnBar(addon, changes)
        }
    }

    // Hides the panel with the bar, and keeps it next to the widget when the bar moves or the panel grows
    Connections {
        target: root.Window.window
        function onVisibleChanged() {
            if (!root.Window.window?.visible)
                panel.hide()
        }
        function onXChanged() { if (panel.visible) root.placePopup() }
        function onYChanged() { if (panel.visible) root.placePopup() }
    }

    Connections {
        target: panel
        function onHeightChanged() { if (panel.visible) root.placePopup() }
    }

    // While changes are pending the panel is pinned, so losing focus or a press on the bar doesn't close it: it asks
    Connections {
        target: panel.window
        function onActiveChanged() {
            Qt.callLater(() => {
                if (panel.visible && !panel.window.active && root.pendingCount > 0)
                    root.asking = true
            })
        }
    }

    Connections {
        target: panel.bar
        ignoreUnknownSignals: true
        function onPressed() {
            if (panel.visible && root.pendingCount > 0)
                root.asking = true
        }
    }

    Text {
        id: iconText

        anchors.centerIn: parent
        text: root.settings.icon
        textFormat: Text.PlainText
        rotation: root.settings.iconRotation
        color: root.settings.textColor
        font.family: root.settings.iconFont.family
        font.weight: root.settings.iconFont.weight
        font.variableAxes: root.settings.iconFont.variableAxes
        font.pixelSize: root.settings.iconSize
    }

    // Handlers rather than a MouseArea, since a handler can take the pointer in a margin past the button
    HoverHandler {
        margin: root.settings.clickMargin
        cursorShape: Qt.PointingHandCursor
    }

    TapHandler {
        margin: root.settings.clickMargin
        onTapped: root.togglePopup()
    }

    PrefsTooltip {
        bar: root.bar
        text: root.settings.tooltip
    }

    BackdropPopup {
        id: panel

        property real reveal: 0

        // Escape and a close of the window come here too. With changes pending it asks; otherwise it's
        // BackdropPopup's own close(), as YASB writes it. It mirrors BackdropPopup.close() from YASB's source as of
        // commit 6475c963 (2026-12-02), so a later change there needs the same change here
        function close() {
            if (root.pendingCount > 0) {
                root.asking = true
                return
            }
            if (!panel.window.visible || panel.closing)
                return
            panel.enter?.stop()
            if (panel.exit) {
                panel.closing = true
                panel.exit.restart()
            } else {
                panel.window.hide()
            }
        }

        title: root.settings.title
        width: root.settings.popupWidth
        height: Math.min(popupContent.implicitHeight, root.Screen.desktopAvailableHeight - 40)
        anchor: root
        font: root.settings.popupFont
        theme: root.theme
        backdropItem: surface
        pinned: root.pendingCount > 0
        enter: NumberAnimation {
            target: panel
            property: "reveal"
            to: 1
            duration: root.settings.popupOpenDuration
            easing.type: Easing.OutCubic
        }
        exit: NumberAnimation {
            target: panel
            property: "reveal"
            to: 0
            duration: root.settings.popupCloseDuration
            easing.type: Easing.InCubic
        }
        onVisibleChanged: {
            if (!visible) {
                reveal = 0
                // Whatever closed it, changes still pending now are dropped
                root.pending = ({})
                root.asking = false
            }
        }

        Rectangle {
            id: surface

            anchors.fill: parent
            radius: root.settings.popupRadius
            color: root.settings.popupColor
            border.width: 1
            border.color: root.settings.popupBorderColor
            opacity: panel.reveal
            scale: 0.85 + panel.reveal * 0.15
            transformOrigin: root.edge === "bottom" ? Item.Bottom : Item.Top

            ColumnLayout {
                id: popupContent

                anchors.fill: parent
                spacing: 0

                RowLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.settings.popupPadding
                    spacing: 4

                    Text {
                        Layout.fillWidth: true
                        text: root.settings.title
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        color: root.settings.popupTextColor
                        font: root.settings.popupTitleFont
                    }

                    // Closes every section, shown while one is open; a long list of open sections is hard to find
                    // your way in
                    ToolButton {
                        // Each heading, and whether its section is open, the first one open until it's toggled
                        readonly property var sections: Logic.groupEntries(root.entries)
                            .map((group, index) => ({ title: group.title,
                                open: Logic.sectionOpen(PrefsBus.openSections, group.title, index === 0) }))
                            .filter(section => section.title !== "")

                        visible: sections.some(section => section.open)
                        text: root.settings.collapseAll
                        font.family: root.settings.iconFont.family
                        font.weight: root.settings.iconFont.weight
                        font.variableAxes: root.settings.iconFont.variableAxes
                        font.pixelSize: 14
                        Accessible.name: qsTr("Collapse all")
                        ToolTip.text: Accessible.name
                        ToolTip.visible: hovered
                        ToolTip.delay: 500
                        onClicked: PrefsBus.setSectionsOpen(sections.map(section => section.title), false)
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: root.settings.popupDividerColor
                }

                Flickable {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    Layout.preferredHeight: rows.implicitHeight + 2 * root.settings.popupPadding
                    clip: true
                    contentHeight: rows.implicitHeight + 2 * root.settings.popupPadding
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    // Tab to a control outside the part of the list that shows scrolls it into view, with room for
                    // its focus ring
                    function showFocus() {
                        const item = list.Window.window?.activeFocusItem ?? null
                        if (item === null || !rows.contains(rows.mapFromItem(item, 0, 0)))
                            return
                        const top = item.mapToItem(list.contentItem, 0, 0).y - 6
                        const bottom = top + item.height + 12
                        if (top < list.contentY)
                            list.contentY = Math.max(0, top)
                        else if (bottom > list.contentY + list.height)
                            list.contentY = Math.min(Math.max(0, list.contentHeight - list.height),
                                                     bottom - list.height)
                    }

                    Connections {
                        target: list.Window.window
                        function onActiveFocusItemChanged() { list.showFocus() }
                    }

                    ColumnLayout {
                        id: rows

                        x: root.settings.popupPadding
                        y: root.settings.popupPadding
                        width: list.width - 2 * root.settings.popupPadding
                        spacing: root.settings.rowSpacing

                        Text {
                            Layout.fillWidth: true
                            visible: root.entries.length === 0
                            wrapMode: Text.Wrap
                            text: qsTr("No settings to show")
                            textFormat: Text.PlainText
                            color: root.settings.popupSecondaryTextColor
                            font: root.settings.popupFont
                        }

                        // The untitled group's rows always show; each heading's rows are in a section that opens
                        // and closes, remembered by PrefsBus
                        Repeater {
                            model: Logic.groupEntries(root.entries)

                            ColumnLayout {
                                id: group

                                required property var modelData
                                required property int index
                                readonly property bool titled: modelData.title !== ""

                                Layout.fillWidth: true
                                spacing: root.settings.rowSpacing

                                Repeater {
                                    model: group.titled ? [] : group.modelData.entries
                                    delegate: entryRow
                                }

                                PrefsSection {
                                    Layout.fillWidth: true
                                    visible: group.titled
                                    title: group.modelData.title
                                    contentSpacing: root.settings.rowSpacing
                                    // The first section opens until the user toggles it, when no rows sit above it
                                    open: Logic.sectionOpen(PrefsBus.openSections, group.modelData.title,
                                                            group.index === 0)
                                    textColor: root.settings.popupTextColor
                                    hoverColor: root.settings.popupHoverColor
                                    restColor: root.settings.popupSectionColor
                                    font: root.settings.popupStrongFont
                                    iconFont: root.settings.iconFont
                                    chevronClosed: root.settings.chevronClosed
                                    chevronOpen: root.settings.chevronOpen
                                    badge: Logic.changedCount(group.modelData.entries, root.pending)
                                    badgeColor: root.settings.badgeColor
                                    badgeTextColor: root.settings.badgeTextColor
                                    onToggled: PrefsBus.setSectionOpen(group.modelData.title, !open)

                                    Repeater {
                                        model: group.titled ? group.modelData.entries : []
                                        delegate: entryRow
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 1
                    color: root.settings.popupDividerColor
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.settings.popupPadding
                    spacing: root.settings.rowSpacing

                    Text {
                        Layout.fillWidth: true
                        visible: root.message !== ""
                        wrapMode: Text.Wrap
                        text: root.message
                        textFormat: Text.PlainText
                        color: root.settings.criticalColor
                        font: root.settings.popupSmallFont
                    }

                    // On its own row: three buttons side by side don't fit the popup's width
                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.reloadNeeded && !root.asking
                        spacing: 8

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: qsTr("Some changes show after a reload")
                            textFormat: Text.PlainText
                            color: root.settings.popupSecondaryTextColor
                            font: root.settings.popupSmallFont
                        }

                        Button {
                            text: qsTr("Reload YASB")
                            onClicked: root.reloadYasb()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: !root.asking
                        spacing: 8

                        Button {
                            text: qsTr("Reset to defaults")
                            flat: true
                            enabled: root.anyNotDefault()
                            onClicked: root.resetAll()
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        Button {
                            text: qsTr("Apply")
                            highlighted: true
                            enabled: root.pendingCount > 0
                            onClicked: root.apply()
                        }
                    }

                    // The question on its own line: beside two buttons it has no room at the popup's width
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: root.asking
                        spacing: root.settings.rowSpacing

                        Text {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            text: qsTr("Apply your changes?")
                            textFormat: Text.PlainText
                            color: root.settings.popupTextColor
                            font: root.settings.popupStrongFont
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8

                            Item {
                                Layout.fillWidth: true
                            }

                            Button {
                                text: qsTr("Discard")
                                onClicked: root.discardAndClose()
                            }

                            Button {
                                text: qsTr("Apply")
                                highlighted: true
                                onClicked: root.applyAndClose()
                            }
                        }
                    }
                }
            }
        }
    }

    // One settings row. Both the untitled group and the sections show their rows with it; a Component declared here
    // sees root, which an inline component wouldn't
    Component {
        id: entryRow

        ColumnLayout {
            id: row

            required property var modelData
            readonly property var entry: modelData
            readonly property var value: root.shownValue(entry)
            // Holds a value that Apply will save
            readonly property bool changed: Object.prototype.hasOwnProperty.call(root.pending, entry.id)

            Layout.fillWidth: true
            spacing: 4
            enabled: root.editable(entry)
            opacity: enabled ? 1 : 0.5

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // A change waiting for Apply: a mark in the accent color, which may be too light for text
                Rectangle {
                    visible: row.changed
                    implicitWidth: 3
                    implicitHeight: label.implicitHeight
                    radius: 1.5
                    color: root.settings.popupChangedColor
                }

                Text {
                    id: label

                    Layout.fillWidth: true
                    text: row.entry.label
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: root.settings.popupTextColor
                    font: row.changed ? root.settings.popupStrongFont : root.settings.popupFont
                }

                // The chosen swatch's name, or a slider's value; a number box shows its own
                Text {
                    visible: text !== ""
                    text: row.entry.style === "swatches" ? Logic.choiceLabel(row.entry, row.value)
                        : row.entry.type === "number" && row.numberControl !== "box"
                            ? Logic.numberText(row.entry, row.value) : ""
                    textFormat: Text.PlainText
                    color: root.settings.popupSecondaryTextColor
                    font: root.settings.popupFont
                }

                Switch {
                    id: toggle

                    visible: row.entry.type === "toggle"
                    Accessible.name: row.entry.label
                    onToggled: root.setValue(row.entry, checked)

                    Binding on checked {
                        value: row.value === true
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                visible: row.entry.style === "buttons"
                spacing: 4

                Repeater {
                    model: row.entry.style === "buttons" ? row.entry.choices : []

                    Button {
                        required property var modelData

                        Layout.fillWidth: true
                        text: modelData.label
                        highlighted: modelData.value === row.value
                        onClicked: root.setValue(row.entry, modelData.value)
                    }
                }
            }

            ComboBox {
                id: dropdown

                Layout.fillWidth: true
                visible: row.entry.style === "dropdown"
                Accessible.name: row.entry.label
                model: row.entry.style === "dropdown" ? row.entry.choices : []
                textRole: "label"
                popup.popupType: Popup.Window
                // Its window is made once and reused, and Windows shows it again under the
                // panel raised since; raising it before it shows keeps it in front
                popup.onAboutToShow: popup.contentItem.Window.window?.raise()
                // The theme's colors: the style picks a light or dark list by Windows' mode, which
                // leaves Latte's dark text on a dark list when Windows is dark
                popup.background: Rectangle {
                    color: root.settings.dropdownColor
                    border.width: 1
                    border.color: root.settings.dropdownBorderColor
                    radius: root.settings.dropdownRadius
                }
                onActivated: index => root.setValue(row.entry, row.entry.choices[index].value)

                Binding on currentIndex {
                    value: Logic.choiceIndex(row.entry, row.value)
                }
            }

            Flow {
                Layout.fillWidth: true
                visible: row.entry.style === "swatches"
                spacing: 6

                Repeater {
                    model: row.entry.style === "swatches" ? row.entry.choices : []

                    Rectangle {
                        id: swatch

                        required property var modelData
                        readonly property bool chosen: modelData.value === row.value

                        width: root.settings.swatchSize
                        height: width
                        radius: width / 2
                        color: modelData.color !== "" ? modelData.color
                            : root.settings.popupDividerColor
                        border.width: chosen ? 2 : 0
                        border.color: root.settings.popupTextColor
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: modelData.label
                        Accessible.checked: chosen
                        Accessible.onPressAction: root.setValue(row.entry, modelData.value)
                        // From the keyboard too: Tab to a swatch, Enter or Space chooses it
                        activeFocusOnTab: true
                        Keys.onReturnPressed: root.setValue(row.entry, modelData.value)
                        Keys.onSpacePressed: root.setValue(row.entry, modelData.value)

                        // A ring round the swatch while the keyboard is on it, apart from the chosen one's border
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -3
                            radius: width / 2
                            color: "transparent"
                            visible: swatch.activeFocus
                            border.width: 2
                            border.color: root.settings.popupTextColor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.setValue(row.entry, swatch.modelData.value)
                        }
                    }
                }
            }

            // A number with few steps is a slider, with a mark at each step only for up to 20; with many, a box to type
            // in, as a slider can't land on one of thousands of values
            readonly property string numberControl: row.entry.type === "number" ? Logic.numberControl(row.entry) : ""

            // A number's keys, the same on a slider and in a box: an arrow moves one step, Shift with an arrow or Page
            // Up and Page Down ten, and Home and End go to the ends
            function numberKey(event: var) {
                const next = Logic.numberKeyValue(row.entry, row.value, event.key,
                                                  (event.modifiers & Qt.ShiftModifier) !== 0)
                if (next === null)
                    return
                root.setValue(row.entry, next)
                // The box doesn't follow the value while it has the keyboard, so it shows the new one itself
                if (row.numberControl === "box")
                    numberBox.value = Math.round((next - row.entry.min) / row.entry.step)
                event.accepted = true
            }

            Slider {
                id: slider

                Layout.fillWidth: true
                visible: row.numberControl === "ticks" || row.numberControl === "slider"
                Accessible.name: row.entry.label
                from: row.entry.type === "number" ? row.entry.min : 0
                to: row.entry.type === "number" ? row.entry.max : 1
                // The style draws two marks for every step, so only a slider with marks gets one; the rest snap
                // through snapNumber, and the arrow keys move by the setting's step
                stepSize: row.numberControl === "ticks" ? row.entry.step : 0
                snapMode: Slider.SnapAlways
                onMoved: root.setValue(row.entry, Logic.snapNumber(row.entry, value))
                Keys.onPressed: event => row.numberKey(event)

                // While dragged, the slider keeps where it is, not the value it had before this was first bound
                Binding on value {
                    when: !slider.pressed
                    value: row.entry.type === "number" ? row.value : 0
                    restoreMode: Binding.RestoreNone
                }
            }

            // The box counts steps from min, so a step that isn't a whole number still counts in whole steps
            SpinBox {
                id: numberBox

                Layout.fillWidth: true
                visible: row.numberControl === "box"
                Accessible.name: row.entry.label
                editable: true
                font: root.settings.popupFont
                from: 0
                to: row.numberControl === "box" ? Math.round((row.entry.max - row.entry.min) / row.entry.step) : 0
                // The value with its unit, as a slider shows beside its label
                textFromValue: (steps, locale) => row.numberControl === "box"
                    ? Logic.numberText(row.entry, Logic.snapNumber(row.entry, row.entry.min + steps * row.entry.step)) : ""
                valueFromText: (text, locale) => {
                    const typed = Number(String(text).replace(/[^0-9.\-]/g, ""))
                    return isFinite(typed) && String(text).trim() !== ""
                        ? Math.round((Logic.snapNumber(row.entry, typed) - row.entry.min) / row.entry.step) : numberBox.value
                }
                onValueModified: root.setValue(row.entry, Logic.snapNumber(row.entry, row.entry.min + value * row.entry.step))
                // Escape puts typing away without closing the panel, while the box has the keyboard
                Keys.onShortcutOverride: event => event.accepted = event.key === Qt.Key_Escape && numberBox.activeFocus
                    && numberBox.contentItem.text !== numberBox.textFromValue(numberBox.value, numberBox.locale)
                Keys.onEscapePressed: numberBox.contentItem.text = numberBox.textFromValue(numberBox.value, numberBox.locale)
                Keys.onPressed: event => row.numberKey(event)

                // While it has the keyboard, the box keeps what it shows, not the value it had before this was first
                // bound, which was the minimum
                Binding on value {
                    when: !numberBox.activeFocus || !numberBox.contentItem.activeFocus
                    value: row.numberControl === "box" ? Math.round((row.value - row.entry.min) / row.entry.step) : 0
                    restoreMode: Binding.RestoreNone
                }
            }

            Text {
                Layout.fillWidth: true
                visible: row.entry.hint !== ""
                wrapMode: Text.Wrap
                text: row.entry.hint
                textFormat: Text.PlainText
                color: root.settings.popupSecondaryTextColor
                font: root.settings.popupSmallFont
            }
        }
    }
}
