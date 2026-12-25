// The rules behind the Prefs widget: gathering and checking the entries, reading the config's settings file and merging
// changes into its sections. Plain JavaScript: QML imports it with `import "prefs-logic.js" as Logic`, and Node loads
// it for the tests.

var TYPES = ["choice", "toggle", "number"]
// A choice with up to this many options is a row of buttons; more make a dropdown
var MAX_BUTTONS = 4
// An addon id names a section, so it may hold only these characters
var ID = /^[A-Za-z0-9][A-Za-z0-9._-]*$/
// A config's id, by YASB's own rule for addon ids (ADDON_ID in YASB's file_store.py): login.name in lower case. YASB
// treats a config whose manifest has any other id as one with no id, and so does Prefs
var CONFIG_ID = /^[a-z0-9-]+\.[a-z][a-z0-9]*$/

function isObject(value) {
    return value !== null && typeof value === "object" && !Array.isArray(value)
}

function isPlain(value) {
    return typeof value === "string" || typeof value === "boolean" || (typeof value === "number" && isFinite(value))
}

function isText(value) {
    return typeof value === "string" && value.trim() !== ""
}

function isNumber(value) {
    return typeof value === "number" && isFinite(value)
}

function has(object, key) {
    return Object.prototype.hasOwnProperty.call(object, key)
}

// A choice as { value, label, color }; a plain value is its own label
function normalizeChoice(choice) {
    if (!isObject(choice))
        return { value: choice, label: String(choice), color: "" }
    return {
        value: choice.value,
        label: choice.label !== undefined ? String(choice.label) : String(choice.value),
        color: choice.color !== undefined && choice.color !== null ? String(choice.color) : "",
    }
}

// Why an item can't be an entry, or "" when it can
function itemProblem(item) {
    if (!isObject(item))
        return "isn't an object"
    if (!isText(item.label))
        return "needs a label"
    if (!isText(item.addon) || !ID.test(item.addon))
        return "needs an addon: an addon id such as avodahrwx.purrlescence"
    if (!isText(item.key))
        return "needs a key"
    if (TYPES.indexOf(item.type) < 0)
        return "has type " + JSON.stringify(item.type) + ", but it must be choice, toggle or number"
    if (item.type === "choice") {
        if (!Array.isArray(item.choices) || item.choices.length === 0)
            return "needs choices"
        var values = item.choices.map(function (choice) { return normalizeChoice(choice).value })
        if (!values.every(isPlain))
            return "has a choice whose value isn't text, a number or true or false"
        if (values.indexOf(item.default) < 0)
            return "has a default that isn't one of its choices"
    } else if (item.type === "toggle") {
        if (typeof item.default !== "boolean")
            return "needs a default of true or false"
    } else {
        if (!isNumber(item.min) || !isNumber(item.max) || !isNumber(item.step))
            return "needs min, max and step as numbers"
        if (item.min >= item.max || item.step <= 0)
            return "needs min below max, and a step above 0"
        if (!isNumber(item.default) || item.default < item.min || item.default > item.max)
            return "needs a default number from min to max"
    }
    return ""
}

function makeEntry(item) {
    var choices = item.type === "choice" ? item.choices.map(normalizeChoice) : []
    var style = item.type
    if (item.type === "choice") {
        var colored = choices.some(function (choice) { return choice.color !== "" })
        style = colored ? "swatches" : choices.length <= MAX_BUTTONS ? "buttons" : "dropdown"
    }
    var number = item.type === "number"
    return {
        id: item.addon + "/" + item.key,
        label: item.label,
        addon: item.addon,
        key: item.key,
        type: item.type,
        default: item.default,
        section: isText(item.section) ? item.section : "",
        hint: isText(item.hint) ? item.hint : "",
        choices: choices,
        min: number ? item.min : 0,
        max: number ? item.max : 0,
        step: number ? item.step : 0,
        unit: isText(item.unit) ? item.unit : "",
        style: style,
    }
}

// The items, checked. An item that breaks the rules is left out, with a line in problems saying why. names, when given,
// names each item in those lines; otherwise it's "Item 1" and so on
function checkEntries(items, names) {
    var entries = []
    var problems = []
    var seen = {}
    var list = Array.isArray(items) ? items : []
    for (var i = 0; i < list.length; i++) {
        var item = list[i]
        var name = (Array.isArray(names) && isText(names[i]) ? names[i] : "Item " + (i + 1))
            + (isObject(item) && isText(item.label) ? " (" + item.label + ")" : "")
        var problem = itemProblem(item)
        if (problem === "" && has(seen, item.addon + "/" + item.key))
            problem = "has the same addon and key as an earlier item"
        if (problem !== "") {
            problems.push(name + " " + problem)
            continue
        }
        seen[item.addon + "/" + item.key] = true
        entries.push(makeEntry(item))
    }
    return { entries: entries, problems: problems }
}

// The author's items, then the items each addon offers through its prefsItems, as { items, names } for checkEntries.
// offers is a list of { addon, title, items }, in the order the addons were found; an addon found twice, on another
// bar, counts once. An offered item is put in its addon's section whatever it says, and the first one without a
// section of its own gets the addon's title as its heading. An offered item whose addon and key the author already
// lists is left out, so the author's version wins
function gatherItems(items, offers) {
    var result = Array.isArray(items) ? items.slice() : []
    var names = result.map(function (item, i) { return "Item " + (i + 1) })
    var taken = {}
    result.forEach(function (item) {
        if (isObject(item))
            taken[item.addon + "/" + item.key] = true
    })
    var seen = {}
    var list = Array.isArray(offers) ? offers : []
    for (var i = 0; i < list.length; i++) {
        var offer = list[i]
        if (!isObject(offer) || !isText(offer.addon) || has(seen, offer.addon) || !Array.isArray(offer.items))
            continue
        seen[offer.addon] = true
        var titled = false
        for (var j = 0; j < offer.items.length; j++) {
            var item = offer.items[j]
            if (isObject(item)) {
                if (has(taken, offer.addon + "/" + item.key))
                    continue
                item = Object.assign({}, item, { addon: offer.addon })
                if (!titled && !isText(item.section))
                    item.section = isText(offer.title) ? offer.title : offer.addon
                titled = true
            }
            result.push(item)
            names.push(offer.addon + " item " + (j + 1))
        }
    }
    return { items: result, names: names }
}

// The config's id, from the text of the config folder's manifest.json, or "config" when it has none that YASB would
// accept. A real id always holds a dot, so it can't be "config"
function configId(manifestText) {
    try {
        var manifest = JSON.parse(manifestText)
        if (isObject(manifest) && typeof manifest.id === "string" && CONFIG_ID.test(manifest.id))
            return manifest.id
    } catch (error) {
        // No manifest, or a broken one
    }
    return "config"
}

// A settings file's text as its values. No text is a file with no values when there is no file yet, and an error when
// the file exists, since a file that can't be read comes back as "". Anything but one JSON object is an error
function parseSettings(text, exists) {
    if (String(text).trim() === "") {
        if (exists === true)
            return { ok: false, values: {}, error: "is empty or couldn't be read" }
        return { ok: true, values: {}, error: "" }
    }
    var parsed
    try {
        parsed = JSON.parse(text)
    } catch (error) {
        return { ok: false, values: {}, error: "isn't valid JSON" }
    }
    if (!isObject(parsed))
        return { ok: false, values: {}, error: "should hold one JSON object" }
    return { ok: true, values: parsed, error: "" }
}

// One addon's section of the parsed file. A missing section has no values; one that isn't an object is an error, and
// so is a file that couldn't be parsed
function sectionOf(file, addon) {
    if (!file.ok)
        return { ok: false, values: {}, error: file.error }
    if (!has(file.values, addon))
        return { ok: true, values: {}, error: "" }
    if (!isObject(file.values[addon]))
        return { ok: false, values: {}, error: "has a \"" + addon + "\" that isn't an object" }
    return { ok: true, values: file.values[addon], error: "" }
}

// The sections of the addons that keep their own settings, from the offers of the addons on the bars, as { addon:
// section }, each section like sectionOf's. An offer with owner true carries a copy of the addon's prefsValues; one
// that isn't an object is a section that can't be read. An addon found twice, on another bar, counts once
function ownedSections(offers) {
    var result = {}
    var list = Array.isArray(offers) ? offers : []
    for (var i = 0; i < list.length; i++) {
        var offer = list[i]
        if (!isObject(offer) || offer.owner !== true || !isText(offer.addon) || has(result, offer.addon))
            continue
        result[offer.addon] = isObject(offer.values)
            ? { ok: true, values: offer.values, error: "" }
            : { ok: false, values: {}, error: "can't be read" }
    }
    return result
}

// Where an addon's values come from: its own storage when it keeps its settings, otherwise its section of the file
function sourceOf(file, owned, addon) {
    return has(owned, addon) ? owned[addon] : sectionOf(file, addon)
}

// changesBySection's result split in two: the sections saved in the settings file, and the changes of the addons that
// keep their own settings, as { addon: { key: value } } for their prefsSave()
function splitChanges(bySection, owned) {
    var file = {}
    var own = {}
    for (var addon in bySection) {
        if (has(owned, addon))
            own[addon] = Object.assign({}, bySection[addon].changes)
        else
            file[addon] = bySection[addon]
    }
    return { file: file, owned: own }
}

function fits(entry, value) {
    if (entry.type === "choice")
        return choiceIndex(entry, value) >= 0
    if (entry.type === "toggle")
        return typeof value === "boolean"
    return isNumber(value) && value >= entry.min && value <= entry.max
}

// The section's value when it fits the entry, otherwise the entry's default
function valueFor(entry, values) {
    return has(values, entry.key) && fits(entry, values[entry.key]) ? values[entry.key] : entry.default
}

function choiceIndex(entry, value) {
    for (var i = 0; i < entry.choices.length; i++) {
        if (entry.choices[i].value === value)
            return i
    }
    return -1
}

function choiceLabel(entry, value) {
    var index = choiceIndex(entry, value)
    return index >= 0 ? entry.choices[index].label : ""
}

function numberText(entry, value) {
    return String(value) + (entry.unit !== "" ? " " + entry.unit : "")
}

// A number on the entry's steps and inside its range, without the float noise steps like 0.1 leave
function snapNumber(entry, value) {
    var clamped = Math.min(entry.max, Math.max(entry.min, value))
    var snapped = entry.min + Math.round((clamped - entry.min) / entry.step) * entry.step
    return Number(Math.min(entry.max, snapped).toFixed(10))
}

// How a number shows: "ticks", a slider with a mark at each step, for up to 20 steps; "slider", one without marks, for
// up to 100; "box", a box to type in with up and down buttons, for more, where a slider can't land on one value. The
// style draws two marks a step, so a port's slider would draw 131,070 of them
function numberControl(entry) {
    var steps = Math.round((entry.max - entry.min) / entry.step)
    return steps <= 20 ? "ticks" : steps <= 100 ? "slider" : "box"
}

// A number's value after a key, or null for a key that doesn't change it: an arrow moves one step, Shift with an arrow
// or Page Up and Page Down ten, and Home and End go to the ends. Key codes are Qt's
var KEYS = { left: 0x01000012, up: 0x01000013, right: 0x01000014, down: 0x01000015, pageUp: 0x01000016,
             pageDown: 0x01000017, home: 0x01000010, end: 0x01000011 }
function numberKeyValue(entry, value, key, shift) {
    if (key === KEYS.home)
        return entry.min
    if (key === KEYS.end)
        return entry.max
    var steps = key === KEYS.right || key === KEYS.up ? 1 : key === KEYS.left || key === KEYS.down ? -1
        : key === KEYS.pageUp ? 10 : key === KEYS.pageDown ? -10 : 0
    if (steps === 0)
        return null
    if (shift && Math.abs(steps) === 1)
        steps *= 10
    return snapNumber(entry, value + steps * entry.step)
}

// Pending changes, { entry id: value }, as { addon: { changes: { key: value }, defaults: { key: default } } }
function changesBySection(entries, pending) {
    var result = {}
    for (var i = 0; i < entries.length; i++) {
        var entry = entries[i]
        if (!has(pending, entry.id))
            continue
        if (!has(result, entry.addon))
            result[entry.addon] = { changes: {}, defaults: {} }
        result[entry.addon].changes[entry.key] = pending[entry.id]
        result[entry.addon].defaults[entry.key] = entry.default
    }
    return result
}

// The file's text with each section's changes set. A key set to its default is removed, and so is a section left
// empty, so the file keeps only real changes. A file that isn't one JSON object, or a section to change that isn't an
// object, is refused, so a hand edit is never lost
function mergeSettings(text, exists, bySection) {
    var parsed = parseSettings(text, exists)
    if (!parsed.ok)
        return { ok: false, text: "", error: parsed.error }
    var result = {}
    for (var name in parsed.values)
        result[name] = parsed.values[name]
    for (var addon in bySection) {
        var section = sectionOf(parsed, addon)
        if (!section.ok)
            return { ok: false, text: "", error: section.error }
        var values = {}
        for (var key in section.values)
            values[key] = section.values[key]
        var changes = bySection[addon].changes
        for (var changed in changes) {
            if (changes[changed] === bySection[addon].defaults[changed])
                delete values[changed]
            else
                values[changed] = changes[changed]
        }
        if (Object.keys(values).length === 0)
            delete result[addon]
        else
            result[addon] = values
    }
    return { ok: true, text: JSON.stringify(result, null, 2) + "\n", error: "" }
}

// The saved sections that no addon on a bar read again
function uncovered(sections, covered) {
    return sections.filter(function (section) { return covered.indexOf(section) < 0 })
}

// The entries in groups for the panel: an entry with a section heading starts a group with that title, and the
// entries after it belong to it. Entries before the first heading form a group with title "", shown without a header
function groupEntries(entries) {
    var groups = []
    entries.forEach(function (entry) {
        if (entry.section !== "" || groups.length === 0)
            groups.push({ title: entry.section, entries: [] })
        groups[groups.length - 1].entries.push(entry)
    })
    return groups
}

// How many of the entries hold a change that Apply will save
function changedCount(entries, pending) {
    return entries.filter(function (entry) {
        return Object.prototype.hasOwnProperty.call(pending, entry.id)
    }).length
}

// Which sections are open, from the state file's text: heading text to true or false. Anything else counts as closed
function parseOpenSections(text) {
    var parsed
    try {
        parsed = JSON.parse(text)
    } catch (e) {
        return {}
    }
    if (parsed === null || typeof parsed !== "object" || Array.isArray(parsed))
        return {}
    var result = {}
    for (var title in parsed) {
        if (parsed[title] === true || parsed[title] === false)
            result[title] = parsed[title]
    }
    return result
}

// Whether a section is open: as saved, or, for a heading the user never toggled, open only when it is the first
// section and no rows sit above it
function sectionOpen(saved, title, first) {
    return Object.prototype.hasOwnProperty.call(saved, title) ? saved[title] === true : first
}

if (typeof module !== "undefined")
    module.exports = { checkEntries, gatherItems, configId, parseSettings, sectionOf, valueFor, choiceIndex,
        choiceLabel, numberText, snapNumber, numberControl, numberKeyValue, changesBySection, mergeSettings, uncovered, groupEntries, changedCount,
        parseOpenSections, sectionOpen, ownedSections, sourceOf, splitChanges }
