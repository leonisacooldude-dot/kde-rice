// Virtual desktops as Roman numerals. Click to switch, scroll to step.
// Bright = has windows, dim = empty, highlighted = current.
import QtQuick
import qs
import qs.components
import qs.services

Pill {
    id: root
    padding: 4
    spacing: 2
    onScrolled: wheel => KWin.switchBy(wheel.angleDelta.y > 0 ? -1 : 1)

    Repeater {
        model: KWin.desktops
        delegate: Item {
            id: ws
            required property var modelData
            required property int index
            readonly property bool active: modelData.id === KWin.current

            implicitWidth: Math.max(label.implicitWidth + 16, 28)
            implicitHeight: Config.pillHeight - 6

            Rectangle {
                anchors.fill: parent
                radius: Config.pillRadius - 2
                color: ws.active ? Config.accent : area.containsMouse ? Config.hover : "transparent"
                Behavior on color { ColorAnimation { duration: 150 } }
            }
            Text {
                id: label
                anchors.centerIn: parent
                text: Config.workspaceLabels[ws.index] ?? (ws.index + 1)
                color: ws.active ? Config.accentText : ws.modelData.windows > 0 ? Config.text : Config.textDim
                font.family: Config.font
                font.pixelSize: Config.fontSize
                font.bold: ws.active
            }
            MouseArea {
                id: area
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: KWin.switchTo(ws.modelData.id)
            }
        }
    }
}
