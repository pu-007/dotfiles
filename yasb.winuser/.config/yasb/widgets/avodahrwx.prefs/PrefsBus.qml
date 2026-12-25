pragma Singleton

import QtQuick
import Yasb
import Yasb.Common
import "prefs-logic.js" as Logic

// One object for every bar, through which the copies of the Prefs widget on each bar work together. After one saves
// the settings file, every copy has the addons on its own bar read their sections again. Before one shows its panel,
// every copy offers the entries the addons on its bar bring. On Apply, it finds the bar that holds an addon which keeps
// its own settings, and has it save them. It also keeps which sections of the panel are open, in a
// file of their own, so they stay open across restarts
QtObject {
    // The sections some addon read again, gathered while `applied` is being handled
    property var covered: []
    // The addons' offers, gathered while `gathering` is being handled
    property var offers: []
    // Whether a copy found the addon `saving` asks for, and whether that addon saved
    property bool saveFound: false
    property bool saveDone: false
    // Which panel sections are open, by heading text. Always reassigned, never changed in place, so bindings that
    // read it run again
    property var openSections: ({})
    readonly property DataFolder dataFolder: DataFolder {}
    readonly property string sectionsFile: dataFolder.file("sections.json")

    signal applied(var sections)
    signal gathering()
    signal saving(string addon, var changes)

    // Tells every copy which sections were saved, and returns the ones some addon read again
    function announce(sections: var): var {
        covered = []
        applied(sections)
        return covered
    }

    function cover(sections: var) {
        covered = covered.concat(sections)
    }

    // Asks every copy for the offers of the addons on its bar, and returns them all, as { addon, title, items }
    function gather(): var {
        offers = []
        gathering()
        return offers
    }

    function contribute(list: var) {
        offers = offers.concat(list)
    }

    // Has the first copy whose bar holds the addon call its prefsSave(changes). False when it didn't save, or when no
    // bar holds it
    function save(addon: string, changes: var): bool {
        saveFound = false
        saveDone = false
        saving(addon, changes)
        return saveFound && saveDone
    }

    function reportSave(done: bool) {
        if (saveFound)
            return
        saveFound = true
        saveDone = done
    }

    // Opens or closes the sections under one heading, and saves which are open
    function setSectionOpen(title: string, open: bool) {
        const next = Object.assign({}, openSections)
        next[title] = open
        openSections = next
        if (!FileStore.write(sectionsFile, JSON.stringify(next, null, 2) + "\n"))
            console.warn("Prefs: couldn't save which sections are open to " + sectionsFile)
    }

    // Opens or closes the sections under each of these headings at once, and saves which are open
    function setSectionsOpen(titles: var, open: bool) {
        const next = Object.assign({}, openSections)
        for (const title of titles)
            next[title] = open
        openSections = next
        if (!FileStore.write(sectionsFile, JSON.stringify(next, null, 2) + "\n"))
            console.warn("Prefs: couldn't save which sections are open to " + sectionsFile)
    }

    Component.onCompleted: openSections = Logic.parseOpenSections(
        FileStore.exists(sectionsFile) ? FileStore.read(sectionsFile) : "")
}
