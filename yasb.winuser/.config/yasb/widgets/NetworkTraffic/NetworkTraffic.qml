import QtQuick
import Yasb.Widgets

NetworkTraffic {
    id: traffic

    // Keep YASB's byte scaling and full units in the popup.
    function compact(rate: real): string {
        const [value, unit] = speed(rate, 0).split(" ")
        return value.replace(/\.0$/, "") + unit[0]
    }

    settings {
        speedUnit: "bytes"
        updateInterval: 1000
        icon: ""
        label: "↓ " + traffic.compact(traffic.stats.downloadRate) + "  ↑ " + traffic.compact(traffic.stats.uploadRate)
        alternateLabel: "↓ {session_downloaded}  ↑ {session_uploaded}"
        textColor: theme.colors.textSecondary
        downColor: theme.colors.accent
        upColor: "#83a598"
        internetColor: theme.colors.accent
    }
}
