// The rules behind Catelier's Komorebi widget: which parts show in each state, and the small drawing of each layout.
// Plain JavaScript: QML imports it with `import "komorebi-logic.js" as Logic`, and Node loads it for the tests.

// Each layout as tiles in a unit square, [x, y, width, height]: a tiny picture of where its windows go
var TILES = {
    "bsp": [[0, 0, 0.5, 1], [0.5, 0, 0.5, 0.5], [0.5, 0.5, 0.25, 0.5], [0.75, 0.5, 0.25, 0.5]],
    "columns": [[0, 0, 1 / 3, 1], [1 / 3, 0, 1 / 3, 1], [2 / 3, 0, 1 / 3, 1]],
    "rows": [[0, 0, 1, 1 / 3], [0, 1 / 3, 1, 1 / 3], [0, 2 / 3, 1, 1 / 3]],
    "grid": [[0, 0, 0.5, 0.5], [0.5, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]],
    "scrolling": [[0, 0, 0.4, 1], [0.45, 0, 0.4, 1], [0.9, 0, 0.1, 1]],
    "vertical-stack": [[0, 0, 0.5, 1], [0.5, 0, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]],
    "horizontal-stack": [[0, 0, 1, 0.5], [0, 0.5, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]],
    "ultrawide-vertical-stack": [[0.25, 0, 0.5, 1], [0, 0, 0.25, 1], [0.75, 0, 0.25, 0.5], [0.75, 0.5, 0.25, 0.5]],
    "right-main-vertical-stack": [[0.5, 0, 0.5, 1], [0, 0, 0.5, 0.5], [0, 0.5, 0.5, 0.5]],
    "monocle": [[0, 0, 1, 1]],
}

// A custom layout, or one komorebi adds later
var OTHER_TILES = [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]]

function layoutKey(name) {
    return String(name || "").replace(/([a-z0-9])([A-Z])/g, "$1-$2").replace(/[_\s]+/g, "-").toLowerCase()
}

function tiles(layout, monocle) {
    return monocle ? TILES.monocle : TILES[layoutKey(layout)] || OTHER_TILES
}

function layoutLabel(layout, monocle) {
    if (monocle)
        return "Monocle"
    var key = layoutKey(layout)
    if (key === "bsp")
        return "BSP"
    var words = key.split("-").join(" ")
    return words.charAt(0).toUpperCase() + words.slice(1)
}

function controlState(connected, paused) {
    return !connected ? "stopped" : paused ? "paused" : "running"
}

function choose(mode, automatic) {
    return mode === "always" ? true : mode === "never" ? false : automatic
}

// Control, "auto": while komorebi is stopped or paused, when its buttons are needed. Layout, "auto": while komorebi
// runs and the active workspace tiles; never while komorebi is stopped, since there's nothing to draw. Nothing at all
// when komorebi isn't installed.
function parts(state, settings) {
    if (!state.installed)
        return { control: false, layout: false, workspaces: false }
    var control = controlState(state.connected, state.paused)
    return {
        control: choose(settings.showControl, control !== "running"),
        layout: state.connected && choose(settings.showLayout, control === "running" && state.tile),
        workspaces: state.connected,
    }
}

if (typeof module !== "undefined")
    module.exports = { TILES, layoutKey, tiles, layoutLabel, controlState, parts }
