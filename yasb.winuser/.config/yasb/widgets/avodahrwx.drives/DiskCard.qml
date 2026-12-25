pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Yasb.Themes
import "drives-logic.js" as Logic

// One physical disk in the Drives popup: its model and type, its health with the reasons when it isn't healthy, the
// readings LibreHardwareMonitor gives, and a row for each of its volumes. Click a volume to open it in
// the file manager Windows opens folders with.
Rectangle {
    id: card

    required property var disk
    // The widget's Settings. Not typed as Drives.Settings: after YASB loads Drives.qml again under a revision URL,
    // such as after an update while it runs, that type no longer matches the one this file sees, and the card would
    // get no settings at all
    required property var settings
    required property Theme theme

    signal openVolume(string letter)

    readonly property string diskState: disk.status.state
    readonly property color stateColor: diskState === "critical" ? settings.criticalColor
        : diskState === "warning" ? settings.warningColor : settings.popupSecondaryTextColor
    // What the card's text and the chip's are read against, with the popup taken as opaque
    readonly property color cardBehind: Qt.tint(Qt.alpha(settings.popupColor, 1), settings.cardColor)
    readonly property color chipBehind: Qt.tint(cardBehind, Qt.alpha(stateColor, 0.15))
    readonly property var readings: Logic.readings(disk)
    readonly property int inner: settings.popupPadding

    function levelColor(level: string): color {
        return level === "critical" ? settings.criticalColor : level === "warning" ? settings.warningColor
            : settings.usageColor
    }

    implicitHeight: content.implicitHeight + 2 * inner
    radius: settings.cardRadius
    color: settings.cardColor
    border.width: 1
    border.color: settings.cardBorderColor

    ColumnLayout {
        id: content

        x: card.inner
        y: card.inner
        width: card.width - 2 * card.inner
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                Text {
                    Layout.fillWidth: true
                    text: card.disk.model
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: card.settings.popupTextColor
                    font: card.settings.popupStrongFont
                }

                Text {
                    Layout.fillWidth: true
                    text: [Logic.describeKind(card.disk), Logic.formatBytes(card.disk.size)].filter(part => part !== "").join(" · ")
                    textFormat: Text.PlainText
                    color: card.settings.popupSecondaryTextColor
                    font: card.settings.popupSmallFont
                }
            }

            // The health chip
            Rectangle {
                implicitWidth: chipRow.implicitWidth + 16
                implicitHeight: 22
                radius: height / 2
                color: Qt.alpha(card.stateColor, 0.15)

                Row {
                    id: chipRow

                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: card.diskState === "critical" ? card.settings.icons.critical
                            : card.diskState === "warning" ? card.settings.icons.warning : card.settings.icons.healthy
                        textFormat: Text.PlainText
                        color: Logic.readable(card.stateColor, card.chipBehind, 3, card.settings.popupTextColor)
                        font.family: card.settings.popupIconFont.family
                        font.pixelSize: 12
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Logic.stateLabel(card.diskState)
                        textFormat: Text.PlainText
                        // The word in the state color where it's readable, otherwise in the text color on the tint
                        color: Logic.readable(card.stateColor, card.chipBehind, 4.5, card.settings.popupTextColor)
                        font: card.settings.popupSmallFont
                    }
                }
            }
        }

        Repeater {
            model: card.disk.status.reasons

            Text {
                required property var modelData

                Layout.fillWidth: true
                text: modelData.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Logic.readable(card.levelColor(modelData.level), card.cardBehind, 4.5,
                                      card.settings.popupTextColor)
                font: card.settings.popupSmallFont
            }
        }

        Flow {
            Layout.fillWidth: true
            visible: card.readings.length > 0
            spacing: 12

            Repeater {
                model: card.readings

                Text {
                    required property var modelData

                    text: modelData.label + " " + modelData.value
                    textFormat: Text.PlainText
                    color: card.settings.popupSecondaryTextColor
                    font: card.settings.popupSmallFont
                }
            }
        }

        Repeater {
            model: card.disk.volumes

            Item {
                id: volumeRow

                required property var modelData

                Layout.fillWidth: true
                implicitHeight: volumeColumn.implicitHeight + 8
                Accessible.role: Accessible.Button
                Accessible.name: Logic.volumeName(modelData) + ", " + Logic.volumeText(modelData)
                Accessible.onPressAction: card.openVolume(modelData.letter)
                // From the keyboard too: Tab to it, Enter or Space opens it
                activeFocusOnTab: true
                Keys.onReturnPressed: card.openVolume(modelData.letter)
                Keys.onSpacePressed: card.openVolume(modelData.letter)

                Rectangle {
                    anchors.fill: parent
                    radius: card.settings.itemRadius
                    color: volumeArea.containsMouse || volumeRow.activeFocus ? card.settings.popupHoverColor
                        : "transparent"
                    // A ring while the keyboard is on it, as the hover color alone is faint
                    border.width: volumeRow.activeFocus ? 2 : 0
                    border.color: card.settings.popupTextColor
                }

                ColumnLayout {
                    id: volumeColumn

                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.leftMargin: 4
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            Layout.fillWidth: true
                            text: Logic.volumeName(volumeRow.modelData)
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            color: card.settings.popupTextColor
                            font: card.settings.popupFont
                        }

                        Text {
                            text: Logic.volumeText(volumeRow.modelData)
                            textFormat: Text.PlainText
                            color: card.settings.popupSecondaryTextColor
                            font: card.settings.popupSmallFont
                        }
                    }

                    // How full it is
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 4
                        radius: 2
                        color: card.settings.trackColor

                        Rectangle {
                            width: parent.width * Math.min(100, volumeRow.modelData.usedPercent) / 100
                            height: parent.height
                            radius: 2
                            color: card.levelColor(volumeRow.modelData.status.state)
                        }
                    }
                }

                MouseArea {
                    id: volumeArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.openVolume(volumeRow.modelData.letter)
                }
            }
        }
    }
}
