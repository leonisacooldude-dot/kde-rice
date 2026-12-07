// A new notification, shown in the middle of the bar for a few seconds (in place of the
// workspaces). Click: open it (chat apps get the reply card) · right-click: hide it.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs
import qs.components
import qs.services

Item {
    id: root
    property var barScreen
    readonly property var n: Notifs.popup
    readonly property bool shown: n !== null && n !== undefined
    property bool hidden: false        // something else (Hey Odysseus) has the middle of the bar

    implicitWidth: Math.min(pill.implicitWidth, 460)
    implicitHeight: Config.pillHeight + 2
    visible: opacity > 0
    opacity: shown && !hidden ? 1 : 0
    scale: shown && !hidden ? 1 : 0.9
    Behavior on opacity { NumberAnimation { duration: 180 } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

    RectangularShadow {   // soft accent glow
        anchors.fill: pill
        radius: pill.radius
        blur: 18
        color: Config.accent
        opacity: 0.35
    }

    Rectangle {
        id: pill
        anchors.fill: parent
        implicitWidth: row.implicitWidth + 22
        radius: height / 2
        color: Config.panelBg
        border.color: Qt.alpha(Config.accent, 0.45)
        border.width: 1

        Row {
            id: row
            x: 5
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            AppIcon {   // sender picture / app icon / first letter
                width: 20; height: 20
                anchors.verticalCenter: parent.verticalCenter
                source: Notifs.icon(root.n)
                name: root.n?.appName ?? ""
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.n?.summary || root.n?.appName || ""
                color: Config.text
                font.family: Config.font
                font.pixelSize: Config.fontSize
                font.bold: true
                width: Math.min(implicitWidth, 150)
                elide: Text.ElideRight
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: (root.n?.body ?? "").replace(/<[^>]*>/g, "").replace(/\s+/g, " ")
                color: Config.textDim
                font.family: Config.font
                font.pixelSize: Config.fontSize
                width: Math.min(implicitWidth, 240)
                elide: Text.ElideRight
                visible: text !== ""
            }
            Rectangle {   // "new" dot
                width: 6; height: 6; radius: 3
                anchors.verticalCenter: parent.verticalCenter
                color: Config.accent
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onContainsMouseChanged: Notifs.hold(containsMouse)
            onClicked: m => {
                if (m.button === Qt.RightButton) Notifs.popup = null;   // hide (stays in the centre)
                else Notifs.activate(root.n, root.barScreen);
            }
        }
    }
}
