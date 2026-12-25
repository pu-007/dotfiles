import QtQuick
import Yasb.Widgets
import "../../lib"

Cpu {
    id: cpu

    settings {
        textColor: theme.colors.textTertiary
    }

    // 9% takes the room of 10%, so the metrics after it don't shift
    FigurePadding {
        widget: cpu
    }

    BarTooltip {
        bar: cpu.bar
        text: cpu.format(qsTr("CPU {info[percent][total]:.0f}% · {info[freq][current]:.0f} MHz"))
    }
}
