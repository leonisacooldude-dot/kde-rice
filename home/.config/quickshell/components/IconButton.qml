// A Nerd Font glyph (plus optional text) that highlights on hover.
import QtQuick
import qs

Item {
    id: root
    property string glyph
    property string label: ""
    property color color: Config.text
    property int size: Config.iconSize
    readonly property bool hovered: mouse.containsMouse
    signal clicked(var mouse)
    signal scrolled(var wheel)

    implicitWidth: Math.max(content.implicitWidth + 8, implicitHeight)
    implicitHeight: Config.pillHeight - 6

    Rectangle {
        anchors.fill: parent
        radius: Config.pillRadius - 2
        color: mouse.containsMouse ? Config.hover : "transparent"
        Behavior on color { ColorAnimation { duration: 120 } }
    }

    Row {
        id: content
        anchors.centerIn: parent
        spacing: 4
        Text {
            text: root.glyph
            color: root.color
            font.family: Config.font
            font.pixelSize: root.size
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            visible: root.label !== ""
            text: root.label
            color: root.color
            font.family: Config.font
            font.pixelSize: Config.fontSize - 1
            anchors.verticalCenter: parent.verticalCenter
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onClicked: m => root.clicked(m)
        onWheel: w => root.scrolled(w)
    }
}
