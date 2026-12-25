import QtQuick
import Yasb.Widgets

Updates {
    id: updates

    // bySource counts the updates of Windows Update, winget and scoop, the three sources there are
    readonly property bool waiting: Object.values(bySource).some(count => count > 0)

    settings {
        hideWhenNone: true
        textColor: theme.colors.textSecondary
    }

    // Placed as Notifications places its dot: on the top right of the icon's square, which sits at the widget's left
    // edge, centered in its height
    Rectangle {
        x: updates.settings.iconSize - 6
        y: Math.round((updates.height - updates.settings.iconSize) / 2) - 1
        width: 6
        height: 6
        radius: 3
        visible: updates.waiting
        color: updates.theme.colors.warning
    }
}
