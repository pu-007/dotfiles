# Prefs for developers

This guide is for people who write themes, layouts and widgets for [YASB](https://github.com/amnweb/yasb) 3, and for
people who share a packaged status bar config. After a note for AI coding agents, it shows how YASB 3 keeps settings
and where Prefs fits in, then covers what you need to support Prefs in an addon or ship it in a config. For
installing and using Prefs, see the [README](README.md).

## Using an AI coding agent

If you build your bar with an AI coding agent and amnweb's [`yasb` skill](https://github.com/amnweb/yasb-skills),
add the Prefs skill too. It teaches the agent what this guide covers: which way to take part, which settings are
worth offering, and how each shows in the panel. The `yasb` skill still covers the widget, theme or layout itself.

In Claude Code:

```
/plugin marketplace add avodahrwx/yasb-addons-prefs
/plugin install prefs@yasb-addons-prefs
```

For another agent, copy the [`.plugins/prefs/skills/yasb-prefs`](.plugins/prefs/skills/yasb-prefs) folder into its
skills folder, next to the `yasb` skill, such as `%USERPROFILE%\.agents\skills\yasb-prefs` for Codex, Gemini CLI
and GitHub Copilot CLI. The `yasb` skill's README lists the folder for each agent.

Then ask for it, for example "let me change this widget's units and update interval from Prefs".

## How YASB 3 keeps settings

YASB 3 has no settings file of its own. A setting lives in one of three places, each further from the code than the
last, and each kept through more kinds of update:

```mermaid
flowchart TB
    subgraph data["%LOCALAPPDATA%\YASB\data: kept through every update"]
        store["An addon's data folder"]
    end
    subgraph config["Config folder: replaced when you install a config addon"]
        copy["A settings copy or wrapper<br>widgets\MyClock\MyClock.qml"]
        subgraph addon["An addon's folder: replaced when the addon updates"]
            defaults["component Settings<br>the defaults"]
        end
    end
    copy -- "sets options on" --> defaults
    defaults -. "reads and writes, with FileStore" .-> store
```

1. **The defaults, in the addon's QML.** A widget keeps its options in `component Settings` at the top of its file.
   A theme or layout keeps them as properties of its root. An update replaces the whole folder, so edits made there
   are lost.
2. **A settings copy, in the config folder.** For one of YASB's own widgets, `yasbc addons install Clock` writes
   `widgets\Clock\Clock.qml` with every option, to change in QML. For an addon, the user writes a small wrapper of
   their own that sets its options. Both outlive an addon update, but not the install of a config addon, which
   replaces the whole config folder after saving a backup.
3. **A data folder, outside the config folder.** `DataFolder` gives each addon its own folder in
   `%LOCALAPPDATA%\YASB\data`, and `FileStore` reads and writes files there. Updates never touch it.

So YASB gives an addon a place to keep settings that survive everything, but no way to edit them, and no signal
when a file changes. Changing a setting still means writing QML.

## Where Prefs fits

Prefs uses the third layer. It keeps the settings of a whole config in one file in its own data folder, and edits
them from a panel on the bar. An addon that already keeps its own settings can stay with them: Prefs then only edits
them, through the addon.

```mermaid
sequenceDiagram
    actor User
    participant File as Settings file
    participant Prefs as Prefs, on each bar
    participant Addon as Your addon
    Note over File,Addon: When the user opens the panel
    Prefs->>Addon: collect prefsItems, and prefsValues<br>when it keeps its own settings
    Prefs->>File: read the rest
    User->>Prefs: change settings, click Apply
    alt Your addon keeps its own settings
        Prefs->>Addon: prefsSave(changes)
    else Prefs' file holds them
        Prefs->>File: write
        Prefs->>Addon: prefsReload(), or set prefsValues
    end
```

Your addon never imports Prefs. It declares a few properties, and Prefs finds them on the bar. Whether it keeps the
user's settings on a bar without Prefs depends on how it gets them, as
[Support Prefs in your addon](#support-prefs-in-your-addon) shows.

The layers below still work. When a setting is a property a wrapper can set, as in the Ocean theme below, a value
set in QML replaces the binding to the file, so the wrapper wins.

## The settings file

The file is `%LOCALAPPDATA%\YASB\data\avodahrwx.prefs\CONFIG_ID.json`. `CONFIG_ID` is the `id` in the config folder's
`manifest.json`, such as `john.myconfig`, or `config` when there's none. The id follows YASB's own rule,
`login.name` in lower case; any other id counts as none, as it does for YASB. Each config has a file of its own.

It holds one section per addon, named after the addon's id, with only the values that differ from the defaults:

```json
{
  "john.ocean": { "accent": "blue", "radius": 12 },
  "john.weather": { "units": "imperial" }
}
```

- Sections keep addons apart, so two addons can use the same key. Keys are plain names at the top of the section.
- When a value goes back to its default, Prefs removes its key, and a section left empty goes too.
- Prefs writes to a temporary file and puts it in place of the old one. Windows refuses that while an editor has the
  file open, and the panel then says it couldn't save.
- Just before it writes, Prefs reads the file again, so a change made by hand in the meantime stays.
- Prefs never writes over a file that isn't one JSON object. The panel greys out the entries until the file is fixed
  or deleted. If only one section is broken, only that addon's entries are greyed out.
- An addon that keeps its own settings has no section here. Prefs leaves an old one alone.

To edit the file by hand, keep it one JSON object, save and close it, and run `yasbc reload`. Which panel sections
are open is kept in `sections.json` beside it.

## Support Prefs in your addon

Every addon that supports Prefs declares these on its root: the root item of a widget, the `Theme` of a theme, or the
root of a layout.

| Property | Required | Purpose |
| --- | --- | --- |
| `readonly property string prefsId` | Yes | Your addon's id, such as `john.weather`. It names your section. |
| `prefsValues` | Yes | Your settings' values, as one object. How it's declared depends on the way you choose below. |
| `readonly property var prefsItems` | To appear in the panel | Your [entries](#entries), without an `addon` field. |
| `readonly property string prefsTitle` | No | The heading above your entries. Defaults to `prefsId`. |

Then choose how your addon gets its values:

| Way | You add | The values live in | On a bar without Prefs |
| --- | --- | --- | --- |
| [Read them with PrefsReader](#read-them-with-prefsreader) | `PrefsReader.qml` and `prefsReload()` | Prefs' file | Your addon keeps them |
| [Keep your own settings](#keep-your-own-settings) | `prefsSave(changes)` | Your own storage | Your addon keeps them |
| [Let Prefs hand them over](#let-prefs-hand-them-over) | Nothing more | Prefs' file | Your addon uses its defaults |

Use PrefsReader, unless your addon already keeps its settings somewhere. Prefs checks for `prefsSave()`, then
`prefsReload()`, then a writable `prefsValues`, and treats your addon the first way it finds.

### Choose your entries sparingly

The panel belongs to the user's whole config, and your entries sit next to every other addon's. If each addon offers
everything, the panel becomes a long list nobody reads. Offer the few settings people actually change, and leave the
rest in your `component Settings`, where a wrapper can still reach them.

- **Start from none.** Most widgets need 0 to 3 entries, and a theme, which sets the look of the whole bar, up to
  about 8. A widget with nothing worth changing doesn't need `prefsItems` at all.
- **Offer a setting when someone who never opens a QML file would want to change it, and would see the change on
  their bar,** such as units, a format, density, or showing a part of the widget. A setting your addon can't work
  without, such as which service to use, belongs there too when there's no other way to ask for it.
- **One entry per idea.** An interval with an off switch is one choice, such as Off, 5, 15, 30 or 60 minutes, not a
  toggle and a slider.
- **Leave the look to the theme.** A widget's own colors, fonts and corners belong in the panel only when the widget
  is meant to differ from the theme.

### Read them with PrefsReader

[`PrefsReader.qml`](PrefsReader.qml) reads your section of Prefs' file. Copy it into your addon's folder and use it by
name. If the folder has a `qmldir`, add `PrefsReader 1.0 PrefsReader.qml` to it. It doesn't need Prefs installed, so
your addon keeps the user's settings on a bar without Prefs, or after they remove it.

The following theme reads its accent and corner size through it:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import Yasb
import Yasb.Themes

Theme {
    id: ocean

    // The name of this theme's section in the config's settings file
    readonly property string prefsId: "john.ocean"
    // Reads that section, with or without Prefs on the bar. PrefsReader.qml is copied into this theme's folder
    readonly property PrefsReader stored: PrefsReader {
        addon: ocean.prefsId
    }
    readonly property var prefsValues: stored.values

    // The file may have been edited by hand, so anything unexpected is the default
    property string accent: prefsValues.accent === "blue" ? "blue" : "teal"
    property real radius: typeof prefsValues.radius === "number" ? prefsValues.radius : 8

    // The settings as the Prefs panel shows them, under this title
    readonly property string prefsTitle: "Ocean"
    readonly property var prefsItems: [
        { label: qsTr("Accent"), key: "accent", type: "choice", default: "teal",
          choices: [{ value: "teal", label: qsTr("Teal"), color: "#2aa198" },
                    { value: "blue", label: qsTr("Blue"), color: "#4a90d9" }] },
        { label: qsTr("Corners"), key: "radius", type: "number", min: 0, max: 16, step: 2, unit: "px", default: 8 },
    ]

    // Prefs calls this after it saves the file
    function prefsReload() {
        stored.reload()
    }

    colors {
        accent: ocean.accent === "blue" ? "#4a90d9" : "#2aa198"
    }

    popup {
        radius: ocean.radius
    }

    menu {
        radius: ocean.radius
    }
}
```

- `prefsValues` is `stored.values`: your section, or `{}` when the file, the section or its JSON is missing or
  broken. `stored.ok` is false for a broken one.
- After each **Apply**, Prefs calls `prefsReload()`, which reads the file again. A hand edit shows after
  `yasbc reload`, since YASB can't tell your addon the file changed.
- The comment at the top of `PrefsReader.qml` has a version number. Copy a newer one when it comes out; your own code
  stays the same.

### Keep your own settings

If your addon already saves its settings, keep them where they are, and let the panel edit them. Your `prefsValues`
shows your current values, and Prefs calls `prefsSave()` with the user's changes on **Apply**.

The following widget keeps its settings in a file in its data folder:

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar
import Yasb.Common

Item {
    id: root

    required property BarBase bar

    // This widget keeps its own settings, in its data folder: %LOCALAPPDATA%\YASB\data\john.clock\settings.json
    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string settingsFile: dataFolder.file("settings.json")
    // The file's values, read when the widget loads and kept up to date by prefsSave(). null when the file is broken,
    // so nothing writes over it
    property var stored: read()

    // Anything unexpected in the file is the default
    readonly property bool seconds: stored?.seconds === true
    readonly property string format: stored?.format === "12h" ? "12h" : "24h"

    // The settings as the Prefs panel shows them, under this title
    readonly property string prefsId: "john.clock"
    readonly property string prefsTitle: "Clock"
    readonly property var prefsItems: [
        { label: qsTr("Seconds"), key: "seconds", type: "toggle", default: false },
        { label: qsTr("Format"), key: "format", type: "choice", default: "24h",
          choices: [{ value: "24h", label: qsTr("24-hour") }, { value: "12h", label: qsTr("12-hour") }] },
    ]
    // The values the panel shows: this widget's own
    readonly property var prefsValues: stored

    // Prefs calls this on Apply with the keys the user changed. True once they're saved
    function prefsSave(changes: var): bool {
        if (stored === null)
            return false
        const next = Object.assign({}, stored, changes)
        if (!FileStore.write(settingsFile, JSON.stringify(next, null, 2) + "\n"))
            return false
        stored = next
        return true
    }

    function read(): var {
        if (!FileStore.exists(settingsFile))
            return {}
        try {
            const values = JSON.parse(FileStore.read(settingsFile))
            return values !== null && typeof values === "object" && !Array.isArray(values) ? values : null
        } catch (error) {
            console.warn(`Clock: ${settingsFile} isn't valid JSON: ${error}`)
            return null
        }
    }

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Label {
        id: label

        anchors.verticalCenter: parent.verticalCenter
        text: root.format === "12h" ? (root.seconds ? "9:41:07 PM" : "9:41 PM") : (root.seconds ? "21:41:07" : "21:41")
    }
}
```

- **Only the changed keys arrive,** so a change your addon made since the panel opened isn't overwritten. **Reset to
  defaults** sends each default as an ordinary value.
- **Return true once the changes are saved,** and `prefsValues` shows them. On false, or an error, the changes stay
  pending and the panel says `Couldn't save Clock's settings`. Other addons' changes are saved as usual.
- **`prefsSave()` is your change signal.** It runs during **Apply**, so your addon changes at once.
- **If `prefsValues` isn't an object,** the panel greys out your entries and says your settings can't be read. The
  example does that for a broken file, so nothing writes over it.
- **On several bars,** Prefs calls `prefsSave()` on one copy of your addon. Update the others yourself, for example
  through a `pragma Singleton` file that holds your settings for every bar.
- **Your storage can be anything:** nested JSON, another format, or several files. The entries' keys are only names
  that your `prefsSave()` maps onto it.

### Let Prefs hand them over

The shortest way: declare a writable `prefsValues`, and Prefs sets it when the bar starts and after each **Apply**.
The catch is in the table above: on a bar without Prefs, your addon runs on its defaults.

```qml
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb.Bar

// A widget ready for Prefs, with one setting: the units it shows the temperature in. Prefs hands it its section,
// "john.weather", of the config's settings file, and shows the entry it offers
Item {
    id: root

    required property BarBase bar

    // The name of this widget's section in the config's settings file
    readonly property string prefsId: "john.weather"
    // The section's values. Prefs fills this in when the bar starts and after each Apply
    property var prefsValues: ({})
    // Straight from the file, which may have been edited by hand, so anything unexpected is the default
    readonly property string units: prefsValues.units === "imperial" ? "imperial" : "metric"

    // The settings as the Prefs panel shows them, under this title
    readonly property string prefsTitle: "Weather"
    readonly property var prefsItems: [
        { label: qsTr("Units"), key: "units", type: "choice", default: "metric",
          choices: [{ value: "metric", label: qsTr("Celsius") }, { value: "imperial", label: qsTr("Fahrenheit") }] },
    ]

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Label {
        id: label

        anchors.verticalCenter: parent.verticalCenter
        text: root.units === "imperial" ? "70 °F" : "21 °C"
    }
}
```

### Keep in mind

- **Check every value.** The file can be edited by hand, so treat anything you don't expect as the default.
- **Give each entry the same `default` your code uses.** If they differ, the panel shows one value while the bar uses
  the other.
- **Use bindings, or `onPrefsValuesChanged`.** Values handed over by Prefs arrive just after the bar is built, before
  it appears, so code in `Component.onCompleted` still sees the defaults.
- **Don't change a `prefsValues` that Prefs hands over.** Prefs replaces the whole object, and never saves what you
  put in it.
- **`prefsItems` can follow your settings.** It's an ordinary binding, and Prefs reads it each time the panel opens.
  A theme can color its accent swatches from the palette in use, for example.
- **An addon on several bars** offers its entries once.

To check your work, put your addon and Prefs on a bar and run `yasbc reload`. Your entries appear in the panel, and
after **Apply** your addon changes at once.

All three examples are complete files in `.tests/examples`, where the tests compile them and run them with Prefs.

### Change how your addon stores its settings

You can change ways at any time without losing your users' settings:

- **You keep your own settings and want Prefs.** Add `prefsId`, `prefsItems`, a `prefsValues` that shows your
  storage, and `prefsSave()`. No settings move.
- **You read Prefs' file and want to drop Prefs.** Keep `PrefsReader`, and remove `prefsItems`. Your users keep the
  settings they chose.
- **Prefs hands you the values and you want to drop Prefs.** Switch to `PrefsReader` first, then drop Prefs as above.
- **You read Prefs' file and want your own storage.** When your own file doesn't exist yet, copy `stored.values` into
  it once, then switch to `prefsSave()`. Prefs leaves your old section alone.
- **You keep your own settings and want Prefs' file instead.** Read your old file as a fallback until the user has
  saved once, such as `stored.values.units ?? old.units ?? "metric"`.
- **A whole config with its own settings file.** Its theme or layout uses `prefsSave()`, like any addon.

## Entries

An entry is one setting in the panel:

| Field | Required | Description |
| --- | --- | --- |
| `label` | Yes | The setting's name in the panel. |
| `key` | Yes | The key in the section. |
| `type` | Yes | `choice`, `toggle` or `number`. |
| `default` | Yes | The addon's own default. The panel shows it when the key isn't set, and **Reset to defaults** returns to it. |
| `addon` | In a config's `items` only | The `prefsId` of the addon whose section holds the value. |
| `section` | No | A heading that starts a new section of the panel, which opens and closes. |
| `hint` | No | One line of help under the setting. |
| `choices` | For `choice` | The values to choose from. |
| `min`, `max`, `step` | For `number` | The range and step, counted from `min`. Up to 20 steps show as a slider with a mark at each step, up to 100 as a slider without marks, and more as a box to type in, with up and down buttons. |
| `unit` | No | Text after a number, such as `px`. |

`choices` is a list of plain values, or of objects with a `value` and an optional `label` and `color`. Up to four
show as buttons, more as a dropdown, and choices with a `color` as swatches. A value can be a string, a number,
`true` or `false`, and the file keeps its type. There's no text type, so a typo can't reach a file the bar reads.

```qml
// Buttons
{ label: qsTr("Density"), key: "density", type: "choice", default: "relaxed",
  choices: [{ value: "relaxed", label: qsTr("Relaxed") }, { value: "compact", label: qsTr("Compact") }] },

// A dropdown: more than four choices. A plain value is its own label
{ label: qsTr("Language"), key: "language", type: "choice", default: "en", choices: ["en", "de", "fr", "es", "nl"] },

// Color swatches
{ label: qsTr("Accent"), key: "accent", type: "choice", default: "teal",
  choices: [{ value: "teal", label: qsTr("Teal"), color: "#2aa198" },
            { value: "blue", label: qsTr("Blue"), color: "#4a90d9" }] },

// A switch
{ label: qsTr("Weekday"), hint: qsTr("Shown before the date"), key: "weekday", type: "toggle", default: true },

// A slider, with its value beside the label
{ label: qsTr("Corners"), key: "radius", type: "number", min: 0, max: 16, step: 2, unit: "px", default: 8 },
```

Prefs leaves out an entry that breaks a rule and writes why to YASB's log, for example
`Prefs: john.weather item 1 (Units) has type "text", but it must be choice, toggle or number`.

## Ship Prefs in a config

If you share a whole config, ship Prefs with it so your users get one panel for everything in it. Your config needs a
`manifest.json` with an `id`, which names its settings file.

1. Install Prefs into your config folder:

   ```powershell
   yasbc addons install avodahrwx.prefs
   ```

2. Create a settings copy, `widgets\MyPrefs\MyPrefs.qml`, with your config's name as the panel's title:

   ```qml
   import QtQuick
   import "../avodahrwx.prefs" as Addon

   Addon.Prefs {
       settings {
           title: qsTr("My config")
       }
   }
   ```

3. In `config.yaml`, add `MyPrefs` to the widgets of every bar, and run `yasbc reload`.

The same settings copy works for anyone who wants to change the panel's title or look on their own bar: put
`MyPrefs` on the bars in place of `avodahrwx.prefs`. Updating Prefs leaves it alone.

### List entries of your own

The panel shows what your addons offer: the theme, the layout, then the widgets. To show entries of your own first,
list them in `items` in your settings copy, each with an `addon` field:

```qml
items: [
    { section: qsTr("Look"), label: qsTr("Corners"), addon: "john.ocean", key: "radius", type: "number",
      min: 4, max: 12, step: 4, unit: "px", default: 8 },
]
```

An addon's entry for an addon and key you already list is left out, so yours wins: here the corners show once, with
your narrower range. You can also list a setting an addon reads but doesn't offer. To show only your entries, set
`gather: false`.

### The widget's options

Set these in the `settings` of a settings copy:

| Option | Default | Description |
| --- | --- | --- |
| `title` | `"Settings"` | The panel's heading. |
| `tooltip` | The title | The text shown when the pointer rests on the button. |
| `items` | `[]` | Your own entries, shown first. |
| `gather` | `true` | If false, the panel shows only your entries. |
| `settingsFile` | The config's settings file | The file Prefs reads and writes. |
| `icon` | `""` | The button's glyph from Segoe Fluent Icons: the "more" dots. |
| `iconRotation` | `90` | Degrees to turn the glyph; 90 makes the dots vertical. |
| `buttonWidth` | `6` | The button's width on the bar. Fonts don't report how wide a glyph is drawn, so set this to suit your glyph. |
| `clickMargin` | `4` | Room past the button on each side that takes clicks too. Keep it at most half the space between widgets. |
| `iconFont`, `iconSize`, `textColor` | From the bar and theme | The button's look. |
| `popupWidth` | `340` | The panel's width. |
| `swatchSize` | `20` | The size of the color swatches. |

The panel's colors, fonts and corners come from the theme, and each has an option too, such as `popupColor`. For the
full list, see `component Settings` at the top of `Prefs.qml`.

## See also

- [Addons that support Prefs](README.md#addons-that-support-prefs).
- [Catelier](https://github.com/avodahrwx/catelier), a complete config with Prefs. Its Purrlescence theme reads its
  own settings file, and its accent swatches follow the flavor in use.
