import QtQuick
import Yasb.Widgets
import "../../lib"

Clock {
    id: clock

    property date now: new Date()

    settings {
        format: "HH:mm"
        font.pixelSize: 14
        font.weight: Font.Bold
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: clock.now = new Date()
    }

    BarTooltip {
        bar: clock.bar
        text: clock.now.toLocaleDateString(Qt.locale(), "dddd d MMMM yyyy")
    }
}
