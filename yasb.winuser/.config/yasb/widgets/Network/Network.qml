import QtQuick
import Yasb.Widgets
import "../../lib"

Network {
    id: network

    settings {
        textColor: theme.colors.textSecondary
    }

    BarTooltip {
        bar: network.bar
        text: [network.connectionName, network.connectionStatus].filter(part => part !== "").join(" · ")
    }
}
