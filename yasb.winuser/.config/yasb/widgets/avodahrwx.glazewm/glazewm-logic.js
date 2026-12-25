// The rules behind Catelier's GlazeWM widget: which parts show, and the drawing of the tiling direction.
// Plain JavaScript: QML imports it with `import "glazewm-logic.js" as Logic`, and Node loads it for the tests.

function choose(mode, automatic) {
    return mode === "always" ? true : mode === "never" ? false : automatic
}

// Binding mode, "auto": only while one is on. Direction, "auto": while GlazeWM runs. Nothing while it doesn't.
function parts(state, settings) {
    if (!state.connected)
        return { bindingMode: false, direction: false, workspaces: false }
    return {
        bindingMode: choose(settings.showBindingMode, state.bindingActive),
        direction: choose(settings.showDirection, true),
        workspaces: true,
    }
}

// Two tiles side by side for horizontal, one above the other for vertical
function directionTiles(direction) {
    return direction === "vertical" ? [[0, 0, 1, 0.5], [0, 0.5, 1, 0.5]] : [[0, 0, 0.5, 1], [0.5, 0, 0.5, 1]]
}

function directionLabel(direction) {
    return direction === "vertical" ? "New windows open below"
        : direction === "horizontal" ? "New windows open beside" : ""
}

if (typeof module !== "undefined")
    module.exports = { parts, directionTiles, directionLabel }
