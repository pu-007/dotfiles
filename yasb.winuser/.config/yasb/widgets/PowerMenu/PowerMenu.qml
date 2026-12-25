import QtQuick
import Yasb.Widgets
import "../../lib"

PowerMenu {
    id: powerMenu

    settings {
        textColor: theme.colors.critical
    }

    BarTooltip {
        bar: powerMenu.bar
        text: qsTr("Power")
    }
}
