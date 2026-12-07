// Small weather icon next to the desktop numbers. Click: the weather card. Hover: the temperature.
import QtQuick
import qs
import qs.services

Item {
    id: root
    property var barScreen: null
    visible: Config.weatherInBar   // dim cloud until there is weather (or no place is set yet)
    readonly property var d: Weather.data

    implicitWidth: row.implicitWidth + 14
    implicitHeight: Config.pillHeight - 6

    Rectangle {
        anchors.fill: parent
        radius: Config.pillRadius - 2
        color: area.containsMouse || (Weather.open && !Weather.closing) ? Config.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 150 } }
    }
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 5
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.d ? Weather.glyph(root.d.now.icon, root.d.now.day) : Weather.glyph("cloudy")
            color: root.d ? Config.text : Config.textDim
            font.family: Config.font
            font.pixelSize: Config.fontSize + 3
        }
        Text {   // the temperature slides out on hover
            anchors.verticalCenter: parent.verticalCenter
            text: root.d ? root.d.now.temp + "°" : ""
            color: Config.text
            font.family: Config.font
            font.pixelSize: Config.fontSize
            width: area.containsMouse && root.d ? implicitWidth : 0
            clip: true
            Behavior on width { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: Weather.toggle(root.barScreen)
    }
}
