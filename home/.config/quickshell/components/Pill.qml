// A rounded "island" that holds widgets in a row.
import QtQuick
import qs

Rectangle {
    id: root
    default property alias content: row.data
    property int padding: 8
    property int spacing: 6
    property bool centered: true
    signal scrolled(var wheel)

    implicitWidth: row.implicitWidth + padding * 2
    implicitHeight: Config.pillHeight
    radius: Config.pillRadius
    color: Config.pillBg
    border.color: Config.pillBorder
    border.width: 1

    MouseArea {   // only for the scroll wheel; clicks pass through to the widgets
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => root.scrolled(wheel)
    }

    Row {
        id: row
        spacing: root.spacing
        anchors.verticalCenter: parent.verticalCenter
        x: root.centered ? (root.width - width) / 2 : root.padding
    }
}
