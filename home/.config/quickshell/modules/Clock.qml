// Time and date. Click: calendar · right-click: switch between 24-hour and 12-hour.
import QtQuick
import Quickshell
import qs
import qs.components
import qs.services

Pill {
    id: root
    property var barScreen
    padding: 4

    Item {
        implicitWidth: col.implicitWidth + 12
        implicitHeight: Config.pillHeight - 4

        Rectangle {
            anchors.fill: parent
            radius: Config.pillRadius - 2
            color: mouse.containsMouse || Time.calendarOpen ? Config.hover : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }

        Column {
            id: col
            anchors.centerIn: parent
            spacing: -2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(Time.date, Time.timeFormat)
                color: Config.text
                font.family: Config.font
                font.pixelSize: Config.fontSize - 1
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(Time.date, Config.dateFormat)
                color: Time.calendarOpen ? Config.accent : Config.textDim
                font.family: Config.font
                font.pixelSize: Config.smallFontSize
            }
        }

        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => {
                if (m.button === Qt.RightButton) Time.toggle24h();
                else Time.toggleCalendar(root.barScreen, Config.screenMargin + root.mapToItem(null, 0, 0).x);
            }
        }
    }
}
