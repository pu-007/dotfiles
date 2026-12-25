import QtQuick
import Yasb.Widgets
import "../../lib"

Launchpad {
    id: launchpad

    settings {
        // No hotkey by default: YASB's alt+l clashes with the alt+h/j/k/l focus keys many tiling setups use. Set one here, such as "win+a"
        hotkey: ""
        icon: "\u2756"
        iconFont.family: "Segoe UI Symbol"
        // Segoe UI Symbol draws it smaller than Fluent icons at the same size
        iconSize: Math.round(theme.bar.iconFont.pixelSize * 1.25)
        textColor: theme.colors.textSecondary
        groupRadius: 12
        tilePadding: 32
    }

    BarTooltip {
        bar: launchpad.bar
        text: qsTr("Apps")
    }
}
