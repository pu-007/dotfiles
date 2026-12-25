// PrefsReader, version 1, from https://github.com/avodahrwx/yasb-addons-prefs (MIT License).
//
// Reads one addon's section of the config's Prefs settings file. Copy this file into your addon's folder and use it
// by name. If the folder has a qmldir, add the line `PrefsReader 1.0 PrefsReader.qml` to it. It doesn't need Prefs
// installed, so your addon keeps the user's settings on a bar without Prefs, or after they remove it:
//
//     readonly property PrefsReader stored: PrefsReader { addon: root.prefsId }
//     readonly property var prefsValues: stored.values
//     function prefsReload() { stored.reload() }
//
// The file is %LOCALAPPDATA%\YASB\data\avodahrwx.prefs\<config id>.json, where the config id is the id in the config
// folder's manifest.json, such as john.myconfig, or "config" when there's none that YASB would accept. Check each value before you use it: the file can be edited by hand.
pragma ComponentBehavior: Bound

import QtQml
import Yasb

QtObject {
    id: reader

    // The id of the addon whose section to read, such as "john.weather"
    required property string addon
    // The section's values, or {} when the file, the section or the JSON is missing or broken
    readonly property var values: state.values
    // False when the file or the section exists but is broken
    readonly property bool ok: state.ok
    // The settings file this reads. Set it only to read another file, such as in a test
    property string file: "%LOCALAPPDATA%\\YASB\\data\\avodahrwx.prefs\\" + configId() + ".json"

    property var state: read()

    // Reads the file again. Prefs calls your prefsReload() after it saves, which calls this
    function reload() {
        state = read()
    }

    function configId(): string {
        if (FileStore.exists("manifest.json")) {
            try {
                const manifest = JSON.parse(FileStore.read("manifest.json"))
                // YASB's own rule for an id: login.name in lower case. Any other id counts as none
                if (typeof manifest?.id === "string" && /^[a-z0-9-]+\.[a-z][a-z0-9]*$/.test(manifest.id))
                    return manifest.id
            } catch (error) {
                // A broken manifest leaves the config id as "config"
            }
        }
        return "config"
    }

    function read(): var {
        if (!FileStore.exists(file))
            return { ok: true, values: {} }
        const isObject = value => value !== null && typeof value === "object" && !Array.isArray(value)
        try {
            const settings = JSON.parse(FileStore.read(file))
            if (!isObject(settings))
                throw new Error("it isn't one JSON object")
            if (!(addon in settings))
                return { ok: true, values: {} }
            if (!isObject(settings[addon]))
                throw new Error(`its "${addon}" isn't an object`)
            return { ok: true, values: settings[addon] }
        } catch (error) {
            console.warn(`PrefsReader: ${file} can't be read, so ${addon} uses its defaults: ${error.message ?? error}`)
            return { ok: false, values: {} }
        }
    }
}
