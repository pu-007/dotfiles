import QtQuick
import Yasb.Widgets
import "../../lib"

ActiveWindow {
    id: activeWindow

    settings {
        maxLength: 96
        monitorExclusive: true
        showIcon: true
    }

    BarTooltip {
        bar: activeWindow.bar
        text: activeWindow.tracker.window.app_name || activeWindow.tracker.window.process?.name || ""
    }
}
