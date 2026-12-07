// Text that scrolls sideways when it doesn't fit.
import QtQuick
import qs

Item {
    id: root
    property string text
    property color color: Config.text
    readonly property bool overflowing: first.implicitWidth > width
    readonly property int loopGap: 40
    readonly property real textWidth: first.implicitWidth

    implicitHeight: first.implicitHeight
    clip: true

    Row {
        id: strip
        spacing: root.loopGap
        anchors.verticalCenter: parent.verticalCenter
        Text { id: first; text: root.text; color: root.color; font.family: Config.font; font.pixelSize: Config.fontSize }
        Text { visible: root.overflowing; text: root.text; color: root.color; font.family: Config.font; font.pixelSize: Config.fontSize }
    }

    NumberAnimation {
        id: scroll
        target: strip
        property: "x"
        from: 0
        to: -(first.implicitWidth + root.loopGap)
        duration: (first.implicitWidth + root.loopGap) / Config.marqueeSpeed * 1000
        loops: Animation.Infinite
        running: root.overflowing && root.visible
        onRunningChanged: if (!running) strip.x = 0
    }

    onTextChanged: { strip.x = 0; if (scroll.running) scroll.restart(); }
}
