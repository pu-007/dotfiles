import QtQuick
import Yasb.Widgets
import "../../lib"

Notifications {
    id: notifications

    settings {
        textColor: theme.colors.textSecondary
        badgeColor: theme.colors.warning
    }

    BarTooltip {
        bar: notifications.bar
        text: notifications.Accessible.name || qsTr("Notifications")
    }
}
