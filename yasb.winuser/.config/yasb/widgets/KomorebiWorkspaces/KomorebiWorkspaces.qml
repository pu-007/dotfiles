pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import Yasb
import Yasb.Bar

Row {
    id: workspaces

    required property BarBase bar
    spacing: 3
    visible: komorebi.connected && !komorebi.paused

    KomorebiWorkspacesModel {
        id: komorebi
        screenName: workspaces.bar.screenName
    }

    Repeater {
        model: workspaces.visible ? komorebi.workspaces.slice(0, 10) : []

        delegate: AbstractButton {
            id: button

            required property var modelData
            visible: modelData.populated
            anchors.verticalCenter: workspaces.verticalCenter
            width: 32
            height: 30
            hoverEnabled: true
            text: String(modelData.index + 1)
            onClicked: komorebi.activateWorkspace(modelData.index)

            HoverHandler {
                cursorShape: Qt.PointingHandCursor
            }

            background: Rectangle {
                radius: 5
                color: button.modelData.active ? workspaces.bar.theme.colors.selected
                    : button.hovered ? workspaces.bar.theme.colors.hover : "transparent"
            }

            contentItem: Label {
                text: button.text
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: button.modelData.active ? workspaces.bar.theme.colors.accent : workspaces.bar.theme.colors.textSecondary
            }
        }
    }
}
