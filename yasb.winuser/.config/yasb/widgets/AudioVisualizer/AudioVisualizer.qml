import QtQuick
import Yasb.Widgets

// YASB's AudioVisualizer, small enough for a pill, at the third level. It hides while nothing plays. It has no
// tooltip: it only moves with the sound
AudioVisualizer {
    settings {
        color: theme.colors.textTertiary
        graphHeight: 14
        barCount: 8
    }
}
