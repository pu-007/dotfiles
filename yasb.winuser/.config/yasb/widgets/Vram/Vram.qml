import QtQuick
import Yasb
import Yasb.Widgets
import "../../lib"

Gpu {
    id: vram

    // Use the raw byte counts before the GPU widget rounds them for display.
    GpuMonitor {
        id: memory
        gpuIndex: vram.settings.gpuIndex
        updateInterval: vram.settings.updateInterval
    }

    settings {
        gpuIndex: 0
        icon: ""
        label: memory.data.mem_total > 0
            ? "VRAM " + Math.round(100 * memory.data.mem_used / memory.data.mem_total) + "%"
            : "VRAM —"
        alternateLabel: "Free {info[mem_free]}"
        textColor: theme.colors.textTertiary
    }

    BarTooltip {
        bar: vram.bar
        text: vram.format(qsTr("{info[name]} · VRAM {info[mem_used]} of {info[mem_total]}"))
    }
}
