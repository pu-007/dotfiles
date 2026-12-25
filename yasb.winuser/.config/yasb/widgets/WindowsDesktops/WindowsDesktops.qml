import QtQuick
import Yasb.Widgets
import "../../lib"

WindowsDesktops {
    id: desktops

    settings {
        textColor: theme.colors.text
        activeBackground: Qt.alpha(theme.colors.accent, 0.3)
        hoverColor: theme.colors.hover
        emptyOpacity: 0.55
        spacing: 4
        buttonPadding: 8
    }

    BarTooltip {
        bar: desktops.bar
        text: qsTr("Virtual desktops")
    }
}
