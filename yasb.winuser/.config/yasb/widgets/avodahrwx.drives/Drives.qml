pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Yasb
import Yasb.Bar
import Yasb.Common
import Yasb.Themes
import "drives-logic.js" as Logic

// Drives: how full a volume is, on the bar, and in the popup every physical disk with its health,
// readings and volumes. Windows gives the disks, volumes and health status, with no admin rights needed.
// LibreHardwareMonitor's web server, while it runs, adds temperature, life, spare area, hours on and data written.
// The icon turns peach or red when a disk or volume needs a look. Right-click opens the volume in
// the file manager Windows opens folders with.
Item {
    id: root

    // A click opens a popup or menu, so the Taboret layout highlights it while the pointer is over it
    readonly property bool hoverHighlight: true

    component Icons: QtObject {
        property string drive
        property string warning
        property string critical
        property string healthy
    }

    component Settings: QtObject {
        required property Theme theme
        readonly property var purr: theme["purrlescence"] ?? null // qmllint disable missing-property

        // The volume on the bar, by its letter
        property string barVolume: "C"
        // Milliseconds between readings, and between readings while the popup is open
        property int updateInterval: 60000
        property int popupInterval: 5000
        // LibreHardwareMonitor's web server (in LibreHardwareMonitor: Options, Remote Web Server, Run). "" to not ask it
        property string lhmUrl: "http://localhost:8085/data.json"
        // Warning and critical levels. Temperatures in °C: NVMe drives use their own limits when they report them
        property real nvmeWarnTemp: 70
        property real nvmeCritTemp: 80
        property real ssdWarnTemp: 60
        property real ssdCritTemp: 70
        property real hddWarnTemp: 50
        property real hddCritTemp: 55
        // Life left, in percent
        property real lifeWarn: 20
        property real lifeCrit: 10
        // Spare area: a warning within this many points of the drive's own threshold, critical at it
        property real spareMargin: 10
        // How full a volume is, in percent
        property real usedWarn: 90
        property real usedCrit: 95
        property color textColor: theme.colors.textSecondary
        // The label in a warning or critical state when the theme's state color is too light for text on the bar
        property color alertTextColor: theme.colors.text
        property color warningColor: theme.colors.warning
        property color criticalColor: theme.colors.critical
        property color usageColor: theme.colors.accent
        property color trackColor: theme.colors.divider
        // Labels on the bar take the bar's font; parts set here replace the bar's
        property font font
        property font iconFont
        iconFont.family: theme.bar.iconFont.family
        iconFont.weight: theme.bar.iconFont.weight
        iconFont.variableAxes: theme.bar.iconFont.variableAxes
        property int iconSize: theme.bar.iconFont.pixelSize
        readonly property Icons icons: Icons {
            drive: "\ueda2"
            warning: "\ue7ba"
            critical: "\uea39"
            healthy: "\ue73e"
        }
        property real itemRadius: purr?.itemRadius ?? 4
        property real cardRadius: purr?.radius ?? 8
        property int rowSpacing: purr?.rowSpacing ?? 8
        property int popupPadding: purr?.popupPadding ?? 12
        property int popupWidth: 380
        property color popupColor: theme.popup.background
        property color popupBorderColor: theme.popup.border
        property color popupTextColor: theme.colors.text
        property color popupSecondaryTextColor: theme.colors.textSecondary
        property color popupDividerColor: theme.colors.divider
        property color popupHoverColor: theme.colors.hover
        property color cardColor: theme.colors.card
        property color cardBorderColor: theme.colors.cardBorder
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
        property font popupIconFont
        popupIconFont.family: theme.popup.iconFont.family
        popupIconFont.weight: theme.popup.iconFont.weight
        popupIconFont.variableAxes: theme.popup.iconFont.variableAxes
    }

    required property BarBase bar
    readonly property Theme theme: bar.theme
    readonly property Settings settings: Settings {
        theme: root.theme
    }

    readonly property string edge: bar.edge
    readonly property bool shown: true

    // Prefs: this widget's section of the settings file, read through PrefsReader so it applies on a bar without
    // Prefs too, and the entries it offers. Prefs calls prefsReload() after each Apply
    readonly property string prefsId: "avodahrwx.drives"
    readonly property PrefsReader stored: PrefsReader {
        addon: root.prefsId
    }
    readonly property var prefsValues: stored.values

    function prefsReload() {
        stored.reload()
    }
    readonly property string prefsTitle: qsTr("Drives")

    // The widget's own settings in Prefs' terms; the defaults Prefs shows; and what applies: a valid Prefs value,
    // otherwise the widget's own
    readonly property var ownSettings: Logic.ownSettings({
        barVolume: settings.barVolume, updateInterval: settings.updateInterval,
        popupInterval: settings.popupInterval, lhmUrl: settings.lhmUrl,
        nvmeWarnTemp: settings.nvmeWarnTemp, nvmeCritTemp: settings.nvmeCritTemp,
        ssdWarnTemp: settings.ssdWarnTemp, ssdCritTemp: settings.ssdCritTemp,
        hddWarnTemp: settings.hddWarnTemp, hddCritTemp: settings.hddCritTemp,
        lifeWarn: settings.lifeWarn, lifeCrit: settings.lifeCrit, spareMargin: settings.spareMargin,
        usedWarn: settings.usedWarn, usedCrit: settings.usedCrit,
    })
    readonly property var defaults: Logic.resolveSettings({}, ownSettings)
    readonly property var resolved: Logic.resolveSettings(prefsValues, ownSettings)
    readonly property string lhmUrl: Logic.lhmAddress(prefsValues, settings.lhmUrl, resolved)

    readonly property var prefsItems: [
        { label: qsTr("Drive on the bar"), key: "barVolume", type: "choice", default: defaults.barVolume,
          choices: Logic.volumeChoices(report.disks, resolved.barVolume, qsTr("not found")) },
        { label: qsTr("Nearly full at"), key: "usedWarn", type: "number", min: 50, max: 100, step: 1, unit: "%",
          default: defaults.usedWarn },
        { label: qsTr("Full at"), key: "usedCrit", type: "number", min: 50, max: 100, step: 1, unit: "%",
          default: defaults.usedCrit },
        { label: qsTr("Read LibreHardwareMonitor"), key: "lhm", type: "toggle", default: defaults.lhm,
          hint: qsTr("For temperature and wear. Turn on its Remote Web Server") },
        { label: qsTr("Its port"), key: "lhmPort", type: "number", min: 1, max: 65535, step: 1,
          default: defaults.lhmPort },
        { label: qsTr("NVMe too warm at"), key: "nvmeWarnTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.nvmeWarnTemp,
          hint: qsTr("For drives that don't report their own limits") },
        { label: qsTr("NVMe too hot at"), key: "nvmeCritTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.nvmeCritTemp },
        { label: qsTr("SSD too warm at"), key: "ssdWarnTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.ssdWarnTemp },
        { label: qsTr("SSD too hot at"), key: "ssdCritTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.ssdCritTemp },
        { label: qsTr("Hard drive too warm at"), key: "hddWarnTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.hddWarnTemp },
        { label: qsTr("Hard drive too hot at"), key: "hddCritTemp", type: "number", min: 30, max: 100, step: 1,
          unit: "°C", default: defaults.hddCritTemp },
        { label: qsTr("Wearing out below"), key: "lifeWarn", type: "number", min: 0, max: 100, step: 1, unit: "%",
          default: defaults.lifeWarn, hint: qsTr("Life left, from LibreHardwareMonitor") },
        { label: qsTr("Worn out below"), key: "lifeCrit", type: "number", min: 0, max: 100, step: 1, unit: "%",
          default: defaults.lifeCrit },
        { label: qsTr("Spare area margin"), key: "spareMargin", type: "number", min: 0, max: 100, step: 1, unit: "%",
          default: defaults.spareMargin, hint: qsTr("Warns this close to the drive's own spare area limit") },
        { label: qsTr("Check every"), key: "updateSeconds", type: "number", min: 10, max: 3600, step: 10,
          unit: qsTr("s"), default: defaults.updateSeconds },
        { label: qsTr("While the popup is open, every"), key: "popupSeconds", type: "number", min: 1, max: 60, step: 1,
          unit: qsTr("s"), default: defaults.popupSeconds },
    ]

    readonly property var thresholds: ({
        nvmeWarnTemp: resolved.nvmeWarnTemp, nvmeCritTemp: resolved.nvmeCritTemp,
        ssdWarnTemp: resolved.ssdWarnTemp, ssdCritTemp: resolved.ssdCritTemp,
        hddWarnTemp: resolved.hddWarnTemp, hddCritTemp: resolved.hddCritTemp,
        lifeWarn: resolved.lifeWarn, lifeCrit: resolved.lifeCrit, spareMargin: resolved.spareMargin,
        usedWarn: resolved.usedWarn, usedCrit: resolved.usedCrit,
    })
    readonly property var report: Logic.evaluate(
        Logic.join(Logic.parseWindows(DrivesState.windowsData), DrivesState.lhmDrives), thresholds)
    readonly property var barVolume: Logic.findVolume(report.disks, resolved.barVolume)
    readonly property color stateColor: report.state === "critical" ? settings.criticalColor
        : report.state === "warning" ? settings.warningColor : settings.textColor
    // The bar's background, as if opaque: what the label and icon are read against
    readonly property color barBehind: Qt.alpha(settings.theme.bar.background, 1)
    // The state color where it stands out enough, WCAG's 4.5:1 for words and 3:1 for icons, otherwise text colors
    readonly property color labelColor: report.state !== "warning" && report.state !== "critical" ? settings.textColor
        : Logic.readable(stateColor, barBehind, 4.5, settings.alertTextColor)
    readonly property color iconColor: Logic.readable(stateColor, barBehind, 3, settings.alertTextColor)
    readonly property string summary: report.state === "ok" ? qsTr("Drives healthy") : Logic.firstReason(report)

    function refresh() {
        DrivesState.refresh()
    }

    // Whether this widget is counted in DrivesState.visibleWidgets, and its popup in DrivesState.openPopups
    property bool countedVisible: false
    property bool countedOpen: false
    function syncCounts(gone: bool) {
        const shownNow = !gone && root.visible
        if (shownNow !== countedVisible) {
            countedVisible = shownNow
            DrivesState.visibleWidgets += shownNow ? 1 : -1
        }
        const openNow = !gone && popup.visible
        if (openNow !== countedOpen) {
            countedOpen = openNow
            DrivesState.openPopups += openNow ? 1 : -1
        }
    }
    onVisibleChanged: syncCounts(false)

    // Opens the volume the way Windows opens any folder: in File Explorer, or in the file manager the user has made
    // Windows' default for folders, such as Directory Opus or Files
    function openVolume(letter: string) {
        Qt.openUrlExternally("file:///" + letter + ":/")
    }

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
        refresh()
        placePopup()
        popup.open()
    }

    implicitWidth: row.implicitWidth
    implicitHeight: row.implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: [Logic.barLabel(barVolume), summary].filter(part => part !== "").join(", ")
    Accessible.onPressAction: togglePopup()
    Keys.onReturnPressed: togglePopup()
    Keys.onSpacePressed: togglePopup()

    // The settings DrivesState polls with, again after each Apply in Prefs, and this widget counted while it shows
    function pollWith() {
        DrivesState.lhmUrl = lhmUrl
        DrivesState.updateInterval = resolved.updateSeconds * 1000
        DrivesState.popupInterval = resolved.popupSeconds * 1000
    }
    onLhmUrlChanged: pollWith()
    onResolvedChanged: pollWith()
    Component.onCompleted: {
        pollWith()
        syncCounts(false)
    }
    // The popup is a separate window, so hide it when the widget is destroyed, and stop counting it
    Component.onDestruction: {
        popup.hide()
        syncCounts(true)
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
        function onVisibleChanged() { root.syncCounts(false) }
        function onHeightChanged() { if (popup.visible) root.placePopup() }
    }

    Row {
        id: row

        height: parent.height
        spacing: 6

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.report.state === "critical" ? root.settings.icons.critical
                : root.report.state === "warning" ? root.settings.icons.warning : root.settings.icons.drive
            textFormat: Text.PlainText
            color: root.iconColor
            font.family: root.settings.iconFont.family
            font.weight: root.settings.iconFont.weight
            font.variableAxes: root.settings.iconFont.variableAxes
            font.pixelSize: root.settings.iconSize
        }

        Label {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: Logic.barLabel(root.barVolume)
            textFormat: Text.PlainText
            color: root.labelColor
            font: root.settings.font
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton)
                root.openVolume(root.barVolume?.letter ?? root.resolved.barVolume)
            else
                root.togglePopup()
        }
    }

    DrivesTooltip {
        bar: root.bar
        text: [root.barVolume ? Logic.volumeName(root.barVolume) + " " + Logic.volumeText(root.barVolume) : "", root.summary]
            .filter(part => part !== "").join(" · ")
    }

    BackdropPopup {
        id: popup

        property real reveal: 0

        title: qsTr("Drives")
        width: root.settings.popupWidth
        height: Math.min(popupContent.implicitHeight, root.Screen.desktopAvailableHeight - 40)
        anchor: root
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

                anchors.fill: parent
                spacing: 0

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.margins: root.settings.popupPadding
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: qsTr("Drives")
                        textFormat: Text.PlainText
                        color: root.settings.popupTextColor
                        font: root.settings.popupTitleFont
                    }

                    Text {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: DrivesState.lhmReached ? qsTr("With readings from LibreHardwareMonitor")
                            : qsTr("Temperatures and wear need LibreHardwareMonitor's web server")
                        textFormat: Text.PlainText
                        color: root.settings.popupSecondaryTextColor
                        font: root.settings.popupSmallFont
                    }
                }

                // The header's bottom line, which the loading bar runs along
                LoadingLine {
                    Layout.fillWidth: true
                    running: DrivesState.windowsReader.running
                    trackColor: root.settings.popupDividerColor
                }

                Flickable {
                    id: list

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: 0
                    Layout.preferredHeight: cards.implicitHeight + 2 * root.settings.popupPadding
                    clip: true
                    contentHeight: cards.implicitHeight + 2 * root.settings.popupPadding
                    boundsBehavior: Flickable.StopAtBounds
                    ScrollBar.vertical: ScrollBar {}

                    ColumnLayout {
                        id: cards

                        x: root.settings.popupPadding
                        y: root.settings.popupPadding
                        width: list.width - 2 * root.settings.popupPadding
                        spacing: root.settings.rowSpacing

                        Repeater {
                            model: root.report.disks

                            DiskCard {
                                required property var modelData

                                Layout.fillWidth: true
                                disk: modelData
                                settings: root.settings
                                theme: root.theme
                                onOpenVolume: letter => root.openVolume(letter)
                            }
                        }

                        Text {
                            Layout.fillWidth: true
                            visible: root.report.disks.length === 0
                            wrapMode: Text.Wrap
                            text: DrivesState.windowsReader.running ? qsTr("Reading...")
                                : DrivesState.windowsReader.error || qsTr("No drives found")
                            textFormat: Text.PlainText
                            color: root.settings.popupSecondaryTextColor
                            font: root.settings.popupFont
                        }
                    }
                }
            }
        }
    }
}
