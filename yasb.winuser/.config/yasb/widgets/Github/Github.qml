import QtQuick
import Yasb.Widgets
import "../../lib"

Github {
    id: github

    settings {
        hideEmpty: false
        textColor: theme.colors.textSecondary
        badgeColor: theme.colors.warning
        unreadColor: theme.colors.accent
    }

    BarTooltip {
        bar: github.bar
        text: github.Accessible.name || qsTr("GitHub notifications")
    }
}
