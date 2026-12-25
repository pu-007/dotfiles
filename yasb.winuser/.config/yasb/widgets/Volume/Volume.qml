import QtQuick
import Yasb.Widgets
import "../../lib"

Volume {
    id: volume

    settings {
        textColor: theme.colors.textSecondary
    }

    BarTooltip {
        bar: volume.bar
        text: volume.Accessible.name || qsTr("Volume")
    }
}
