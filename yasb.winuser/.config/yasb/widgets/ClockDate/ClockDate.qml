import QtQuick
import Yasb.Widgets
import "../../lib"

Clock {
    id: clockDate

    property date now: new Date()

    color: clockDate.bar.theme.colors.textSecondary

    settings {
        format: "yyyy-MM-dd"
        alternateFormat: "ddd d MMM"
        font.pixelSize: 12
        font.weight: Font.Normal
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: clockDate.now = new Date()
    }

    BarTooltip {
        bar: clockDate.bar
        text: clockDate.now.toLocaleDateString(Qt.locale(), "dddd d MMMM yyyy")
    }
}
