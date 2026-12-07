// Study timer, only while study mode is on: time left in this focus block / break, and how many done.
// Left click: pause · middle click: skip to the next part · right click: the quiz card.
import QtQuick
import qs
import qs.components
import qs.services

Pill {
    id: root
    property var barScreen: null
    visible: Study.active
    padding: 3
    readonly property bool focus_: Study.phase === "focus"
    readonly property color tint: Study.paused ? Config.textDim : focus_ ? Config.accent : Config.text

    IconButton {
        glyph: root.focus_ ? Config.iTimer : Config.iCoffee
        color: root.tint
        label: Study.fmt(Study.left) + (Study.paused ? " paused" : "") + (Study.blocks ? "  ·  " + Study.blocks : "")
        onClicked: m => {
            if (m.button === Qt.RightButton) Quiz.toggle(root.barScreen);
            else if (m.button === Qt.MiddleButton) Study.skip();
            else Study.togglePause();
        }
    }

    Rectangle {   // how far through this part
        parent: root
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        x: 8
        height: 2
        radius: 1
        width: (root.width - 16) * (1 - Study.left / Math.max(1, Study.total))
        color: root.tint
        opacity: 0.8
    }
}
