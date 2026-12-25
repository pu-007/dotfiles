import QtQuick
import Yasb.Widgets
import "../../lib"

Memory {
    id: memory

    settings {
        textColor: theme.colors.textTertiary
    }

    // 9% takes the room of 10%, so the metrics after it don't shift
    FigurePadding {
        widget: memory
    }

    BarTooltip {
        bar: memory.bar
        text: memory.format(qsTr("Memory {virtual_mem_percent:.0f}% · {virtual_mem_used} of {virtual_mem_total}"))
    }
}
