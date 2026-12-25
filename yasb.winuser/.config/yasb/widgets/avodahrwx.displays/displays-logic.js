// The rules behind the Displays widget: reading the helper's output, the tiles, the display settings, the Prefs
// entries, the right click's target, the bar icon and the tooltip. Plain JavaScript: QML imports it with `import "displays-logic.js" as Logic`,
// and Node loads it for the tests.

var LAYOUTS = ["extend", "clone", "single", "other"]
// The right click's pair until the user picks one in Prefs
var DEFAULT_FIRST = "extend"
var DEFAULT_SECOND = "only:main"

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

var ROTATIONS = [0, 90, 180, 270]

function positiveInt(value) {
    return typeof value === "number" && isFinite(value) && value > 0 && Math.floor(value) === value
}

function byHighest(a, b) {
    return b - a
}

// An active monitor's display settings from the helper's mode, rotation, hdr, modes and native fields, or null for a
// monitor that's off or a report without them
function parseDisplay(monitor) {
    if (monitor.active !== true || !isObject(monitor.mode) || !Array.isArray(monitor.modes))
        return null
    var mode = monitor.mode
    if (!positiveInt(mode.width) || !positiveInt(mode.height) || !positiveInt(mode.rate))
        return null
    var modes = []
    monitor.modes.forEach(function (entry) {
        if (!isObject(entry) || !positiveInt(entry.width) || !positiveInt(entry.height) || !Array.isArray(entry.rates))
            return
        var rates = entry.rates.filter(function (rate) { return positiveInt(rate) }).sort(byHighest)
        if (rates.length > 0)
            modes.push({ width: entry.width, height: entry.height, rates: rates })
    })
    var native = isObject(monitor.native) && positiveInt(monitor.native.width) && positiveInt(monitor.native.height)
        ? { width: monitor.native.width, height: monitor.native.height } : null
    var hdr = isObject(monitor.hdr) ? monitor.hdr : {}
    return {
        width: mode.width,
        height: mode.height,
        rate: mode.rate,
        hz: typeof mode.hz === "number" && isFinite(mode.hz) && mode.hz > 0 ? mode.hz : mode.rate,
        rotation: ROTATIONS.indexOf(monitor.rotation) >= 0 ? monitor.rotation : 0,
        hdrSupported: hdr.supported === true,
        hdrOn: hdr.on === true,
        modes: modes,
        native: native,
    }
}

// The change waiting for Keep, from the helper: { id, label, deadline } (deadline in Unix milliseconds), or null
function parsePending(value) {
    if (!isObject(value) || typeof value.id !== "string" || value.id === ""
            || typeof value.deadline !== "number" || !isFinite(value.deadline))
        return null
    return { id: value.id, label: typeof value.label === "string" ? value.label : "", deadline: value.deadline }
}

// Where a monitor that's on sits on the desktop, its top left corner as { x, y }, or null
function parsePosition(value) {
    if (!isObject(value) || typeof value.x !== "number" || typeof value.y !== "number" || !isFinite(value.x)
        || !isFinite(value.y))
        return null
    return { x: value.x, y: value.y }
}

// The helper's output as { ok, state, error }. A state is { layout, monitors, pending }, and each monitor
// { id, name, connection, active, main, hmonitor, display }; hmonitor is the monitor's Windows handle (HMONITOR) as a
// number, 0 when the monitor is off; display is the monitor's settings (see parseDisplay) or null
function parseState(text) {
    var parsed
    try {
        parsed = JSON.parse(text)
    } catch (error) {
        return { ok: false, state: null, error: "The helper's output isn't JSON" }
    }
    if (!isObject(parsed))
        return { ok: false, state: null, error: "The helper's output isn't an object" }
    if (typeof parsed.error === "string")
        return { ok: false, state: null, error: parsed.error }
    if (LAYOUTS.indexOf(parsed.layout) < 0 || !Array.isArray(parsed.monitors))
        return { ok: false, state: null, error: "The helper's output has no layout or monitors" }
    var monitors = []
    for (var i = 0; i < parsed.monitors.length; i++) {
        var monitor = parsed.monitors[i]
        if (!isObject(monitor) || typeof monitor.id !== "string" || monitor.id === "")
            return { ok: false, state: null, error: "Monitor " + (i + 1) + " in the helper's output has no id" }
        monitors.push({
            id: monitor.id,
            name: typeof monitor.name === "string" && monitor.name !== "" ? monitor.name : "Monitor " + (i + 1),
            connection: typeof monitor.connection === "string" ? monitor.connection : "",
            active: monitor.active === true,
            main: monitor.main === true,
            hmonitor: typeof monitor.hmonitor === "number" && isFinite(monitor.hmonitor) ? monitor.hmonitor : 0,
            position: parsePosition(monitor.position),
            alias: "",
            display: parseDisplay(monitor),
        })
    }
    return { ok: true, state: { layout: parsed.layout, monitors: monitors, pending: parsePending(parsed.pending) },
        error: "" }
}

// The message the helper wrote as {"error": "..."} in its error output, or fallback when there is none
function errorText(errorOutput, fallback) {
    var lines = String(errorOutput === undefined || errorOutput === null ? "" : errorOutput).split(/\r?\n/)
    for (var i = 0; i < lines.length; i++) {
        var line = lines[i].trim()
        if (line === "")
            continue
        try {
            var parsed = JSON.parse(line)
            if (isObject(parsed) && typeof parsed.error === "string")
                return parsed.error
        } catch (error) {
            // A line of PowerShell's own error text
        }
    }
    return fallback
}

// Monitors that are on, left to right as Windows' Display settings arranges them, then top to bottom
function byPosition(state) {
    return monitorsOf(state).filter(function (monitor) { return monitor.active && monitor.position !== null })
        .sort(function (a, b) { return a.position.x - b.position.x || a.position.y - b.position.y })
}

// The monitors' ids in the order to show them, remembered between reads: it learns from the positions of the
// monitors that are on whenever two or more are, so the order still holds while only one is on. A monitor that's
// off keeps its place; monitors new to it go by position. remembered is the last order, an array of ids
function rememberOrder(state, remembered) {
    var order = Array.isArray(remembered)
        ? remembered.filter(function (id) { return typeof id === "string" && id !== "" }) : []
    var placed = byPosition(state).map(function (monitor) { return monitor.id })
    if (placed.length < 2)
        return order
    var known = placed.every(function (id) { return order.indexOf(id) >= 0 })
    if (!known)
        return placed.concat(order.filter(function (id) { return placed.indexOf(id) < 0 }))
    // The places the monitors that are on held, filled with them in their order now
    var result = order.slice()
    var next = 0
    for (var i = 0; i < result.length; i++) {
        if (placed.indexOf(result[i]) >= 0)
            result[i] = placed[next++]
    }
    return result
}

// order.json's text as an array of ids, or [] when it's missing or broken: the order is then learned again
function parseOrder(text) {
    try {
        var parsed = JSON.parse(text)
        return Array.isArray(parsed) ? parsed.filter(function (id) { return typeof id === "string" && id !== "" }) : []
    } catch (error) {
        return []
    }
}

// The names you gave your monitors, from aliases.json in the data folder: { "monitor id": "name" }. Names that aren't
// text, or are only spaces, are dropped, and a broken file starts over
function parseAliases(text) {
    try {
        var parsed = JSON.parse(text)
        if (!isObject(parsed) || Array.isArray(parsed))
            return {}
        var result = {}
        for (var id in parsed) {
            if (typeof parsed[id] === "string" && parsed[id].trim() !== "")
                result[id] = parsed[id].trim()
        }
        return result
    } catch (error) {
        return {}
    }
}

// The aliases with one monitor's name set, or removed when the name is empty, as a new object
function setAlias(aliases, id, name) {
    var result = {}
    if (isObject(aliases)) {
        for (var key in aliases)
            result[key] = aliases[key]
    }
    var trimmed = typeof name === "string" ? name.trim() : ""
    if (trimmed === "")
        delete result[id]
    else
        result[id] = trimmed
    return result
}

// The state with its monitors in the remembered order. Those it doesn't know follow: on ones left to right, then
// the rest as the helper listed them
function arrange(state, order) {
    if (!isObject(state))
        return state
    var ids = Array.isArray(order) ? order : []
    var list = monitorsOf(state)
    var placed = byPosition(state).map(function (monitor) { return monitor.id })
    function rank(monitor) {
        var known = ids.indexOf(monitor.id)
        if (known >= 0)
            return known
        var position = placed.indexOf(monitor.id)
        return ids.length + (position >= 0 ? position : placed.length + list.indexOf(monitor))
    }
    var sorted = list.slice().sort(function (a, b) { return rank(a) - rank(b) })
    return { layout: state.layout, monitors: sorted, pending: state.pending }
}

// The state with each monitor's alias, from aliases.json, { "monitor id": "name" }
function withAliases(state, aliases) {
    if (!isObject(state) || !isObject(aliases))
        return state
    var monitors = monitorsOf(state).map(function (monitor) {
        var alias = aliases[monitor.id]
        var copy = {}
        for (var key in monitor)
            copy[key] = monitor[key]
        copy.alias = typeof alias === "string" ? alias.trim() : ""
        return copy
    })
    return { layout: state.layout, monitors: monitors, pending: state.pending }
}

function monitorsOf(state) {
    return isObject(state) && Array.isArray(state.monitors) ? state.monitors : []
}

function activeMonitors(state) {
    return monitorsOf(state).filter(function (monitor) { return monitor.active })
}

function indexOf(state, id) {
    var list = monitorsOf(state)
    for (var i = 0; i < list.length; i++) {
        if (list[i].id === id)
            return i
    }
    return -1
}

function find(state, id) {
    var index = indexOf(state, id)
    return index >= 0 ? monitorsOf(state)[index] : null
}

// A monitor's display settings straight from the state, or null for a monitor that's gone, off or has none
function displayOf(state, id) {
    var monitor = find(state, id)
    return monitor && isObject(monitor.display) ? monitor.display : null
}

// The main display, or the first monitor that's on when none is marked
function mainMonitor(state) {
    var list = monitorsOf(state)
    for (var i = 0; i < list.length; i++) {
        if (list[i].main)
            return list[i]
    }
    var on = activeMonitors(state)
    return on.length > 0 ? on[0] : null
}

// The monitor's alias, or its name, with its number when another connected monitor has the same name. Monitors are
// numbered from the left, as Windows' Display settings arranges them
function displayName(state, monitor) {
    if (typeof monitor.alias === "string" && monitor.alias !== "")
        return monitor.alias
    var same = monitorsOf(state).filter(function (other) { return other.name === monitor.name }).length
    return same > 1 ? monitor.name + " (" + (indexOf(state, monitor.id) + 1) + ")" : monitor.name
}

// The tooltip on a monitor's name: what its number means, and how to rename it
function cardTip(state, monitor) {
    return "Monitor " + (indexOf(state, monitor.id) + 1) + " from the left, as arranged in Windows' Display settings,"
        + " which may number it differently.\nRight-click to rename"
}

// Under the monitor's name in the popup: its number, its connection, and whether it's the main display or off
function subtitle(state, monitor) {
    var parts = ["Monitor " + (indexOf(state, monitor.id) + 1)]
    if (monitor.connection !== "")
        parts.push(monitor.connection)
    if (!monitor.active)
        parts.push("Off")
    else if (monitor.main)
        parts.push("Main display")
    return parts.join(" · ")
}

// The layout in use as a tile's value: "extend" or "clone" with every monitor on, "only:ID" with one on, and ""
// for anything else, such as two of three monitors extended
function current(state) {
    var list = monitorsOf(state)
    var on = activeMonitors(state)
    if (on.length === 0)
        return ""
    if (state.layout === "single" && on.length === 1)
        return "only:" + on[0].id
    if (on.length === list.length && (state.layout === "extend" || state.layout === "clone"))
        return state.layout
    return ""
}

// The tiles in order: Extended, Mirrored, then one per monitor. Each is { value, label, screens }, where screens
// says for each monitor whether the tile's drawing lights it, and Mirrored draws a single screen. There are none
// with fewer than two monitors
function tiles(state) {
    var list = monitorsOf(state)
    if (list.length < 2)
        return []
    var result = [
        { value: "extend", label: "Extended", title: "Extended", screens: list.map(function () { return true }) },
        { value: "clone", label: "Mirrored", title: "Mirrored", screens: [true] },
    ]
    list.forEach(function (monitor) {
        // A tile has room for little: the monitor's alias, or its number; its tooltip has the whole name
        var short = typeof monitor.alias === "string" && monitor.alias !== "" ? monitor.alias
            : String(indexOf(state, monitor.id) + 1)
        result.push({
            value: "only:" + monitor.id,
            label: short + " only",
            title: displayName(state, monitor) + " only",
            monitor: monitor.id,
            screens: list.map(function (other) { return other.id === monitor.id }),
        })
    })
    return result
}

// A layout value in words, for the tiles, Prefs and the tooltip
function label(state, value) {
    if (value === "extend")
        return "Extended"
    if (value === "clone")
        return "Mirrored"
    if (value === "only:main")
        return "Main display only"
    if (typeof value === "string" && value.indexOf("only:") === 0) {
        var monitor = find(state, value.slice(5))
        return monitor ? displayName(state, monitor) + " only" : "A monitor that isn't connected"
    }
    return "Custom layout"
}

// The layout in use in words, for the tooltip
function layoutName(state) {
    if (!isObject(state))
        return "Displays"
    var on = activeMonitors(state)
    if (state.layout === "extend")
        return "Extended"
    if (state.layout === "clone")
        return "Mirrored"
    if (state.layout === "single" && on.length === 1)
        return displayName(state, on[0]) + " only"
    return "Custom layout"
}

// "only:main" as the main display's own value; "" for a monitor that isn't connected or a value that's no layout
function resolve(state, value) {
    if (value === "extend" || value === "clone")
        return value
    if (value === "only:main") {
        var main = mainMonitor(state)
        return main ? "only:" + main.id : ""
    }
    if (typeof value === "string" && value.indexOf("only:") === 0)
        return find(state, value.slice(5)) ? value : ""
    return ""
}

// The two layouts the right click swaps between, from the saved values. When a saved value names a monitor that
// isn't connected, the default pair, with fellBack set
function swapPair(state, first, second) {
    var a = resolve(state, typeof first === "string" ? first : DEFAULT_FIRST)
    var b = resolve(state, typeof second === "string" ? second : DEFAULT_SECOND)
    if (a !== "" && b !== "")
        return { first: a, second: b, fellBack: false }
    return { first: resolve(state, DEFAULT_FIRST), second: resolve(state, DEFAULT_SECOND), fellBack: true }
}

// Where a right click goes: the second of the pair while the first is in use, otherwise the first. layout is ""
// when there's nowhere to go: one monitor, or a pair that only leads to the layout in use
function swapTarget(state, first, second) {
    if (monitorsOf(state).length < 2)
        return { layout: "", fellBack: false }
    var pair = swapPair(state, first, second)
    var now = current(state)
    var target = now === pair.first ? pair.second : pair.first
    return { layout: target === now ? "" : target, fellBack: pair.fellBack }
}

// The two Prefs entries for the right click's pair, each with a choice for every layout on offer now
function prefsItems(state) {
    var choices = [
        { value: "extend", label: "Extended" },
        { value: "clone", label: "Mirrored" },
        { value: "only:main", label: "Main display only" },
    ]
    monitorsOf(state).forEach(function (monitor) {
        choices.push({ value: "only:" + monitor.id, label: displayName(state, monitor) + " only" })
    })
    return [
        { label: "Right click switches between", key: "swapFirst", type: "choice", default: DEFAULT_FIRST,
          choices: choices },
        { label: "and", key: "swapSecond", type: "choice", default: DEFAULT_SECOND, choices: choices },
    ]
}

// A switch's layout: the monitors on once this one is turned on or off, extended. "" when none would be left on
function customLayout(state, id, on) {
    var ids = monitorsOf(state)
        .filter(function (monitor) { return monitor.id === id ? on : monitor.active })
        .map(function (monitor) { return monitor.id })
    return ids.length === 0 ? "" : "custom:" + ids.join(",")
}

// The bar's glyph for the state, from icons { extend, clone, single, unknown }; the plain one while an error shows
function iconFor(state, icons, error) {
    if (typeof error === "string" && error !== "")
        return icons.unknown
    if (!isObject(state))
        return icons.unknown
    if (state.layout === "extend")
        return icons.extend
    if (state.layout === "clone")
        return icons.clone
    if (state.layout === "single")
        return icons.single
    return icons.unknown
}

// The bar's tooltip: the layout in use, and what a right click does
function tooltip(state, swap) {
    var text = layoutName(state)
    if (swap.layout !== "")
        text += ". Right click: " + label(state, swap.layout)
    if (swap.fellBack)
        text += ". A monitor picked in Prefs isn't connected, so the right click uses Extended and the main display"
    return text
}

// The popup's line when a switch fails
function switchError(state, layout) {
    if (typeof layout === "string" && layout.indexOf("custom:") === 0)
        return "Windows couldn't turn that monitor on or off"
    return "Windows couldn't switch to " + label(state, layout)
}

function resolutionLabel(width, height) {
    return width + " × " + height
}

// The Resolution drop-down: each resolution once, largest first, the monitor's own marked as recommended
function modeTable(display) {
    if (!isObject(display) || !Array.isArray(display.modes))
        return []
    var native = isObject(display.native) ? display.native : null
    return display.modes.slice()
        .sort(function (a, b) { return b.width * b.height - a.width * a.height || b.width - a.width })
        .map(function (entry) {
            var recommended = native !== null && entry.width === native.width && entry.height === native.height
            return {
                value: entry.width + "x" + entry.height,
                width: entry.width,
                height: entry.height,
                rates: entry.rates,
                label: resolutionLabel(entry.width, entry.height) + (recommended ? " (recommended)" : ""),
                recommended: recommended,
            }
        })
}

// A refresh rate as Windows Settings writes it: a whole-number rate one below another on the list is the NTSC rate,
// that one over 1.001 (59 is 59.94 Hz next to 60)
function rateLabel(rate, rates) {
    if (Array.isArray(rates) && rates.indexOf(rate + 1) >= 0)
        return Math.round((rate + 1) / 1.001 * 100) / 100 + " Hz"
    return rate + " Hz"
}

// The rate to use after picking a resolution: the current one when it's offered, otherwise the highest
function rateFor(entry, currentRate) {
    if (!isObject(entry) || !Array.isArray(entry.rates) || entry.rates.length === 0)
        return 0
    return entry.rates.indexOf(currentRate) >= 0 ? currentRate : entry.rates[0]
}

function modeLabel(width, height, rate, rates) {
    return resolutionLabel(width, height) + " at " + rateLabel(rate, rates)
}

function orientations() {
    return [
        { value: 0, label: "Landscape" },
        { value: 90, label: "Portrait" },
        { value: 180, label: "Landscape (flipped)" },
        { value: 270, label: "Portrait (flipped)" },
    ]
}

function orientationLabel(degrees) {
    var list = orientations()
    for (var i = 0; i < list.length; i++) {
        if (list[i].value === degrees)
            return list[i].label
    }
    return list[0].label
}

// Which parts of a monitor card's Display settings show: the section for a monitor that's on and reported its
// settings, HDR where it's supported, and the main display button on any other monitor
function controlsFor(monitor) {
    var display = isObject(monitor) ? monitor.display : null
    var on = isObject(display) && monitor.active === true
    return { settings: on, hdr: on && display.hdrSupported === true, makeMain: on && monitor.main !== true }
}

// A pending change's countdown at the time now (milliseconds): whole seconds left, and whether it ran out
function pendingState(pending, now) {
    if (!isObject(pending) || typeof pending.deadline !== "number")
        return { active: false, seconds: 0, expired: false }
    return {
        active: true,
        seconds: Math.max(0, Math.ceil((pending.deadline - now) / 1000)),
        expired: now >= pending.deadline,
    }
}

// The drawing on the bar: the layout in use, or "other" (a monitor with a question mark) for anything else or an error
function iconShape(state, error) {
    if ((typeof error === "string" && error !== "") || !isObject(state))
        return "other"
    return state.layout === "extend" || state.layout === "clone" || state.layout === "single" ? state.layout : "other"
}

// Whether the helper refused Keep or Revert only because the change had already ended (its timer, or the other button,
// got there first), which needs no error line
function refusalIsQuiet(errorOutput) {
    return String(errorOutput === undefined || errorOutput === null ? "" : errorOutput)
        .indexOf("No change is waiting for Keep") !== -1
}

// The popup's line when Windows refuses a resolution, refresh rate or rotation
function settingError(label) {
    return "Windows couldn't set " + label
}

if (typeof module !== "undefined")
    module.exports = { parseState, errorText, refusalIsQuiet, monitorsOf, activeMonitors, displayName, rememberOrder,
        arrange, withAliases, parseAliases, setAlias, cardTip, parseOrder,
        subtitle, current, tiles, label, layoutName, swapPair, swapTarget, prefsItems, customLayout, iconFor, tooltip, switchError,
        resolutionLabel, modeTable, rateLabel, rateFor, modeLabel, orientations, orientationLabel, controlsFor,
        pendingState, iconShape, settingError, displayOf }
