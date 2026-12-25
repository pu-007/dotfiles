import QtQuick
import Yasb.Widgets
import "../../lib"

Gpu {
    id: gpu

    settings {
        // NVIDIA GeForce RTX 5070 Ti Laptop GPU
        gpuIndex: 0
        label: "{info[utilization]:.0f}%"
        textColor: theme.colors.textTertiary
        temperatureColor: theme.colors.warning
    }

    // 9% takes the room of 10%, so the metrics after it don't shift
    FigurePadding {
        widget: gpu
    }

    BarTooltip {
        bar: gpu.bar
        // A card without a temperature sensor reports 0, so the temperature is left out then, as in YASB's popup
        text: gpu.format(Number(gpu.format("{info[temp]}")) > 0
            ? qsTr("{info[name]} · {info[utilization]:.0f}% · {info[temp]} °C")
            : qsTr("{info[name]} · {info[utilization]:.0f}%"))
    }
}
