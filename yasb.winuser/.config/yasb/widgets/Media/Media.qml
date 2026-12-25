import QtQuick
import Yasb.Widgets
import "../../lib"

Media {
    id: media

    settings {
        textColor: theme.colors.textSecondary
        activeColor: theme.colors.accent
        maxLabelWidth: 180
        imageRadius: 12
    }

    BarTooltip {
        bar: media.bar
        text: media.label
    }
}
