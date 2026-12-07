// System tray (Discord, Steam, etc). Left = open, right = menu, middle = secondary.
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs
import qs.components

Pill {
    padding: 7
    spacing: 8
    visible: SystemTray.items.values.length > 0

    Repeater {
        model: SystemTray.items
        delegate: MouseArea {
            id: item
            required property SystemTrayItem modelData
            implicitWidth: 16; implicitHeight: 16
            anchors.verticalCenter: parent?.verticalCenter
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor

            onClicked: m => {
                if (m.button === Qt.LeftButton && !modelData.onlyMenu) modelData.activate();
                else if (m.button === Qt.MiddleButton) modelData.secondaryActivate();
                else if (modelData.hasMenu) menu.open();
            }
            onWheel: w => modelData.scroll(w.angleDelta.y, false)

            IconImage { anchors.fill: parent; source: item.modelData.icon }

            QsMenuAnchor {
                id: menu
                menu: item.modelData.menu
                anchor.item: item
                anchor.edges: Edges.Bottom
                anchor.gravity: Edges.Bottom
            }
        }
    }
}
