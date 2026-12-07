// Weather pill: icon, temperature, conditions, place. Data is the bar's last forecast (lockdata.qml).
import QtQuick

Rectangle {
    id: pill
    property var data_: ({})
    property color textColor
    property color dimColor
    property color accent
    property color panel
    property color border_
    property string fontName

    readonly property var w: data_.weather ?? null
    visible: !!w
    height: 56
    width: row.implicitWidth + 36
    radius: height / 2
    color: Qt.alpha(panel, 0.72)
    border.width: 1
    border.color: border_

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 12
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: pill.w ? pill.w.glyph : ""
            color: pill.accent
            font.family: pill.fontName
            font.pixelSize: 28
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: pill.w ? pill.w.temp + "°" : ""
            color: pill.textColor
            font.family: pill.fontName
            font.pixelSize: 22
            font.weight: Font.Bold
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Text {
                text: pill.w ? pill.w.text : ""
                color: pill.textColor
                font.family: pill.fontName
                font.pixelSize: 13
            }
            Text {
                text: pill.w ? `${pill.w.place} · H ${pill.w.hi}° L ${pill.w.lo}°` : ""
                color: pill.dimColor
                font.family: pill.fontName
                font.pixelSize: 12
            }
        }
    }
}
