pragma Singleton

import QtQuick
import Yasb
import "drives-logic.js" as Logic

// The readings every Drives widget shows, and the one drives.ps1 run and one LibreHardwareMonitor poll that make
// them. A singleton, so the widgets on every bar share one set of readings instead of each bar polling on its own
QtObject {
    id: drives

    // From the widgets' settings, which every bar's widget shares, as they come from the same config
    property string lhmUrl: "http://localhost:8085/data.json"
    property int updateInterval: 60000
    property int popupInterval: 5000
    // A new address from Prefs is asked at once, from a clean slate
    onLhmUrlChanged: {
        lhmFailures = 0
        if (visibleWidgets > 0)
            fetchLhm()
    }
    // How many Drives widgets are visible, and how many of their popups are open, across every bar: the readings
    // refresh only while one is visible, and faster while a popup is open
    property int visibleWidgets: 0
    property int openPopups: 0
    readonly property int interval: openPopups > 0 ? popupInterval : updateInterval

    property var lhmDrives: []
    property bool lhmReached: false
    // The disks and volumes Windows gave, set only when a run's output differs from the last one
    property var windowsData: null
    property string windowsText: ""
    property string lhmText: "[]"
    property int lhmFailures: 0
    property var lhmRequest: null

    readonly property string scriptPath: decodeURIComponent(String(Qt.resolvedUrl("drives.ps1"))
        .replace(/^file:\/\/\//, "")).replace(/\//g, "\\")
    // Windows PowerShell by its full path, so a program named powershell.exe elsewhere on PATH is never run
    readonly property string powershell: (Environment.value("SystemRoot") || "C:\\Windows")
        + "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"

    readonly property Process windowsReader: Process {
        command: [drives.powershell, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File",
            drives.scriptPath]
        format: "json"
        timeout: 30000
        interval: drives.interval
        active: drives.visibleWidgets > 0
        onFinished: drives.takeWindows(String(output))
    }

    readonly property Timer lhmPoll: Timer {
        interval: drives.interval
        running: drives.visibleWidgets > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: drives.fetchLhm()
    }

    // Qt's XMLHttpRequest has no timeout, so a request that hangs is aborted after this
    readonly property Timer lhmTimeout: Timer {
        interval: 4000
        onTriggered: drives.abortLhm()
    }

    // A reading that matches the last one changes nothing, so the cards stay as they are between polls
    function setLhm(found: var, reached: bool) {
        const text = JSON.stringify(found)
        if (text !== lhmText) {
            lhmText = text
            lhmDrives = found
        }
        lhmReached = reached
    }

    // One bad poll keeps the last readings; the second bad poll in a row clears them
    function lhmFailed() {
        lhmFailures += 1
        if (lhmFailures >= 2)
            setLhm([], false)
    }

    // Asks LibreHardwareMonitor for its readings, one request at a time. When it doesn't answer, the widgets show
    // Windows' data alone
    function fetchLhm() {
        if (lhmUrl === "") {
            lhmFailures = 0
            setLhm([], false)
            return
        }
        if (lhmRequest !== null)
            return
        const request = new XMLHttpRequest()
        lhmRequest = request
        lhmTimeout.restart()
        request.onreadystatechange = () => {
            if (request.readyState !== XMLHttpRequest.DONE || drives.lhmRequest !== request)
                return
            drives.lhmRequest = null
            drives.lhmTimeout.stop()
            let found = null
            try {
                if (request.status === 200)
                    found = Logic.parseLhm(JSON.parse(request.responseText))
            } catch (error) {
                found = null
            }
            if (found === null) {
                drives.lhmFailed()
            } else {
                drives.lhmFailures = 0
                drives.setLhm(found, true)
            }
        }
        request.open("GET", lhmUrl)
        request.send()
    }

    function abortLhm() {
        const request = lhmRequest
        lhmRequest = null
        if (request !== null)
            request.abort()
        lhmFailed()
    }

    // Parses a finished run's text once, and only when it differs from the last run's
    function takeWindows(text: string) {
        if (text === windowsText)
            return
        try {
            windowsData = JSON.parse(text)
            windowsText = text
        } catch (error) {
            console.warn("Drives: unreadable output from drives.ps1")
        }
    }

    function refresh() {
        windowsReader.run()
        fetchLhm()
    }
}
