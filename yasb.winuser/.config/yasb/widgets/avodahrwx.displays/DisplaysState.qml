pragma Singleton

import QtQuick
import Yasb
import Yasb.Common
import "displays-logic.js" as Logic

// The display state every Displays widget shows, and the one helper run that reads and changes it. A singleton, so
// the widgets on every bar share one state and one helper, which outlast a popup closing or a bar being rebuilt. A
// change waiting for Keep, and the timer that puts it back, belong to the helper; this singleton shows them
QtObject {
    id: displays

    // The last state the helper read: { layout, monitors, pending }, or null before the first one
    property var state: null
    // The helper's output that state was read from
    property string stateText: ""
    // A short line for the popup after a run failed, "" after one that worked
    property string error: ""
    readonly property bool busy: runner.running
    // The running (or last) job: its helper arguments, and the popup's line if it fails
    property var job: ({ args: [], fail: "" })
    // The jobs that run, in order, once the helper is free. Always reassigned, never changed in place, so bindings
    // that read it re-evaluate
    property var queue: []
    // True while the helper changes something (a layout or a setting), not while it only reads
    readonly property bool switchRunning: runner.running && job.args.length > 0 && job.args[0] !== "list"
    // True when a new change may be requested: none is waiting for Keep, running, or queued. Keep and Revert are
    // exempt and always queue
    readonly property bool canChange: pending === null && !switchRunning
        && !queue.some(queued => queued.args[0] !== "list")
    // The change waiting for Keep, as the helper reports it: { id, label, deadline }, or null. The helper keeps it in a
    // file with its own timer, so it outlives YASB restarting on the screen change
    readonly property var pending: state !== null && state.pending !== undefined ? state.pending : null
    // The deadline of the pending change Keep or Revert was last pressed for, so a second press does nothing
    property double answered: 0
    // The deadline of the pending change the popup was last opened for, so reading the same change again never
    // reopens a popup the user closed
    property double shownDeadline: 0
    // How many Displays popups are open, across every bar, so a change shows Keep and Revert in one popup only
    property int openPopups: 0
    // The time, kept current each second while a change is pending, for the countdown
    property double now: Date.now()
    readonly property var countdown: Logic.pendingState(pending, now)
    // Each monitor card's Display settings section, open or closed, by monitor id, for as long as YASB runs
    property var openSections: ({})

    // Windows PowerShell by its full path, so a program named powershell.exe elsewhere on PATH is never run
    readonly property string powershell: (Environment.value("SystemRoot") || "C:\\Windows")
        + "\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
    readonly property string script: decodeURIComponent(String(Qt.resolvedUrl("displays.ps1"))
        .replace(/^file:\/\/\//, "")).replace(/\//g, "\\")
    // The helper keeps a change waiting for Keep, and its log, in the widget's data folder
    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string pendingFile: dataFolder.file("pending.json")
    // The monitors' ids, left to right as Windows' Display settings last arranged them with two or more on, so the
    // order holds while only one is on. Kept in the data folder, so it holds after YASB restarts too
    readonly property string orderFile: dataFolder.file("order.json")
    property var order: []
    // The names you gave your monitors in the popup, { "monitor id": "name" }, kept in the data folder
    readonly property string aliasesFile: dataFolder.file("aliases.json")
    property var aliases: ({})

    // Gives a monitor your own name, or Windows' name back when the name is empty
    function rename(id: string, name: string) {
        const next = Logic.setAlias(aliases, id, name)
        if (JSON.stringify(next) === JSON.stringify(aliases))
            return
        aliases = next
        FileStore.write(aliasesFile, JSON.stringify(next, null, 2) + "\n")
    }

    function makeJob(args: var, fail: string): var {
        return { args: args, fail: fail }
    }

    function start(started: var) {
        job = started
        runner.command = [powershell, "-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-File", script]
            .concat(pendingFile !== "" ? ["-PendingFile", pendingFile] : [], started.args)
        runner.run()
    }

    // Runs a job now, or at the end of the queue once the helper is free. No job is ever dropped
    function run(wanted: var) {
        if (runner.running) {
            queue = queue.concat([wanted])
            return
        }
        start(wanted)
    }

    // Reads the state again, once the helper is free. Every job prints the state, so a read behind another job
    // would be redundant. keepError leaves the popup's error line as it is, for the reads while a change waits for
    // Keep, so a failed Keep or Revert's message stays until the user acts again
    function refresh(keepError: bool) {
        const read = makeJob(["list"], "")
        read.keepError = keepError === true
        if (runner.running) {
            if (queue.length === 0)
                queue = [read]
            return
        }
        start(read)
    }

    // Switches to a layout: extend, clone, only:ID, only:main or custom:ID,ID,...
    function apply(layout: string) {
        if (layout === "" || !canChange)
            return
        run(makeJob(["set", layout], Logic.switchError(state, layout)))
    }

    // Resolution and refresh rate, until Keep; label names it, such as "2560 × 1440 at 144 Hz". The helper remembers
    // the mode to put back
    function setMode(id: string, width: int, height: int, rate: int, label: string) {
        if (canChange)
            run(makeJob(["mode", id, width + "x" + height + "@" + rate, label], Logic.settingError(label)))
    }

    // Orientation in degrees, until Keep; label names it, such as "Portrait". The helper remembers the rotation to
    // put back
    function setRotation(id: string, degrees: int, label: string) {
        if (canChange)
            run(makeJob(["rotate", id, String(degrees), label], Logic.settingError(label)))
    }

    // name is the monitor's name, for the error line
    function setHdr(id: string, on: bool, name: string) {
        if (canChange)
            run(makeJob(["hdr", id, on ? "on" : "off"],
                on ? qsTr("Windows couldn't turn HDR on for %1").arg(name)
                   : qsTr("Windows couldn't turn HDR off for %1").arg(name)))
    }

    function makeMain(id: string, name: string) {
        if (canChange)
            run(makeJob(["main", id], qsTr("Windows couldn't make %1 the main display").arg(name)))
    }

    // Saves the pending change
    function keep() {
        if (pending === null || answered === pending.deadline)
            return
        answered = pending.deadline
        run(makeJob(["keep", pending.id], qsTr("Windows couldn't save the display settings")))
    }

    // Puts the monitor back to what it had before the pending change
    function revert() {
        if (pending === null || answered === pending.deadline)
            return
        answered = pending.deadline
        run(makeJob(["revert", pending.id], qsTr("Windows couldn't put back the display settings")))
    }

    function setSectionOpen(id: string, open: bool) {
        const sections = Object.assign({}, openSections)
        sections[id] = open
        openSections = sections
    }

    // Starts the first queued job, if any
    function next() {
        if (queue.length === 0)
            return
        const first = queue[0]
        queue = queue.slice(1)
        start(first)
    }

    // After a change failed or its output couldn't be read: a read, so the popup shows what's really on. The helper
    // deletes its pending file when applying fails, and its timer puts back a change that was applied
    function recover() {
        // This job keeps the failed change's error line showing; only a later job of the user's clears it
        const read = makeJob(["list"], "")
        read.keepError = true
        queue = queue.concat([read])
    }

    // The job's helper run failed or printed nothing readable; stderr is the helper's error output
    function failed(done: var, stderr: string) {
        if (done.args.length === 0 || done.args[0] === "list") {
            error = qsTr("Couldn't read the displays")
            return
        }
        const answer = done.args[0] === "keep" || done.args[0] === "revert"
        if (answer)
            answered = 0
        // A refused Keep or Revert on a change that already ended has nothing to report
        error = answer && Logic.refusalIsQuiet(stderr) ? "" : Logic.errorText(stderr, done.fail)
        recover()
    }

    property Process helper: Process {
        id: runner

        shell: false
        timeout: 15000
        encoding: "utf-8"
        onFinished: {
            const done = displays.job
            const parsed = Logic.parseState(runner.output)
            if (parsed.ok) {
                // Only a state that differs replaces the last one, so the reads each second while a change waits
                // for Keep don't make every binding on the state (and the popup's cards) run again
                const text = runner.output.trim()
                if (text !== displays.stateText) {
                    displays.stateText = text
                    const order = Logic.rememberOrder(parsed.state, displays.order)
                    if (JSON.stringify(order) !== JSON.stringify(displays.order)) {
                        displays.order = order
                        FileStore.write(displays.orderFile, JSON.stringify(order) + "\n")
                    }
                    displays.state = Logic.arrange(parsed.state, order)
                }
                if (done.keepError !== true)
                    displays.error = ""
                // YASB picks the bar for the main display only when it starts, so after a new main display it
                // reloads, as `yasbc reload` would
                if (done.args.length > 0 && done.args[0] === "main")
                    reloader.run()
                // An HDR mode set can finish after the helper returns, so read once more
                if (done.args.length > 0 && done.args[0] === "hdr")
                    displays.queue = [displays.makeJob(["list"], "")].concat(displays.queue)
            } else {
                console.warn("Displays: " + parsed.error)
                displays.failed(done, runner.errorOutput)
            }
            displays.next()
        }
        onFailed: reason => {
            const done = displays.job
            console.warn("Displays: " + Logic.errorText(runner.errorOutput, reason))
            displays.failed(done, runner.errorOutput)
            displays.next()
        }
    }

    // Reloads YASB with yasbc, from the folder of the YASB that runs this widget
    property Process reloader: Process {
        id: reloader

        shell: false
        timeout: 15000
        // yasbc.exe beside yasb.exe; on PATH when YASB was started without a folder
        command: {
            const program = String(Qt.application.arguments[0] ?? "")
            const cut = Math.max(program.lastIndexOf("\\"), program.lastIndexOf("/"))
            return [cut >= 0 ? program.slice(0, cut) + "\\yasbc.exe" : "yasbc.exe", "reload"]
        }
        onFailed: reason => console.warn("Displays: couldn't reload YASB: " + reason)
    }

    // While a change waits for Keep: keep the countdown current and read the state each second, so the strip goes when
    // the helper's timer, Keep or Revert ends the change
    property Timer ticker: Timer {
        interval: 1000
        repeat: true
        triggeredOnStart: true
        running: displays.pending !== null
        onTriggered: {
            displays.now = Date.now()
            displays.refresh(true)
        }
    }

    // A switch adds or removes screens, and so does plugging a monitor in or out
    property Connections screens: Connections {
        target: Qt.application
        function onScreensChanged() {
            displays.refresh()
        }
    }

    Component.onCompleted: {
        order = Logic.parseOrder(FileStore.exists(orderFile) ? FileStore.read(orderFile) : "")
        aliases = Logic.parseAliases(FileStore.exists(aliasesFile) ? FileStore.read(aliasesFile) : "")
        refresh()
    }
}
