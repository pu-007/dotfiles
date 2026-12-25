import QtQuick
import Yasb.Bar

Bar {
    centerSlot.stretch: false
    padding: 14
    spacing: 12
    radius: 8
    border.width: 0
    color: Qt.alpha(theme.colors.background, 0.78)

    // Apply the local palette to the shared bar, widget and popup defaults.
    Component.onCompleted: {
        theme.bar.font.family = "JetXW"
        theme.bar.font.pixelSize = 16
        theme.bar.iconFont.pixelSize = 20
        theme.popup.font.family = theme.bar.font.family
        theme.menu.font.family = theme.bar.font.family
        theme.menu.font.pixelSize = 16

        const colors = theme.colors
        colors.background = "#282828"
        colors.backgroundSecondary = "#1d2021"
        colors.text = "#ebdbb2"
        colors.textSecondary = "#d5c4a1"
        colors.textTertiary = "#bdae93"
        colors.textDisabled = "#928374"
        colors.textOnAccent = colors.background
        colors.accent = "#8ec07c"
        colors.success = "#b8bb26"
        colors.warning = "#fabd2f"
        colors.critical = "#fb4934"
        colors.card = "#3c3836"
        colors.control = colors.card
        colors.controlHover = "#504945"
        colors.controlPressed = "#32302f"
        colors.hover = Qt.alpha(colors.text, 0.08)
        colors.pressed = Qt.alpha(colors.text, 0.12)
        colors.selected = Qt.alpha(colors.accent, 0.17)
        colors.divider = Qt.alpha(colors.text, 0.10)
        colors.cardBorder = "transparent"
        colors.controlBorder = "transparent"
        colors.border = colors.divider
        theme.popup.background = Qt.alpha(colors.background, 0.94)
        theme.menu.background = colors.background
    }
}
