// "Hey Odysseus" in the middle of the bar: listening… → what it heard ✓ (or ✗ didn't catch that).
// Right-click: stop listening (mute). Shown over the workspaces and notifications.
import QtQuick
import QtQuick.Effects
import Quickshell
import qs
import qs.services

Item {
    id: root
    readonly property bool shown: Voice.shown
    readonly property bool listening: Voice.state === "listening"
    readonly property bool failed: Voice.state === "fail"
    readonly property color tint: failed ? Config.accentAlt : Config.accent

    implicitWidth: Math.min(pill.implicitWidth, 420)
    implicitHeight: Config.pillHeight + 2
    visible: opacity > 0
    opacity: shown ? 1 : 0
    scale: shown ? 1 : 0.9
    Behavior on opacity { NumberAnimation { duration: 160 } }
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack } }

    RectangularShadow {   // glow; breathes while listening
        id: glow
        anchors.fill: pill
        radius: pill.radius
        blur: 20
        spread: 1
        color: root.tint
        opacity: 0.4
        SequentialAnimation on opacity {
            running: root.listening && root.visible
            loops: Animation.Infinite
            NumberAnimation { to: 0.75; duration: 650; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.3; duration: 650; easing.type: Easing.InOutSine }
            onStopped: glow.opacity = 0.4
        }
    }

    Rectangle {
        id: pill
        anchors.fill: parent
        implicitWidth: row.implicitWidth + 24
        radius: height / 2
        color: Config.panelBg
        border.color: Qt.alpha(root.tint, 0.55)
        border.width: 1

        Row {
            id: row
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8

            Text {   // mic / tick / cross
                anchors.verticalCenter: parent.verticalCenter
                text: root.listening ? Config.iMic : root.failed ? Config.iClose : Config.iCheck
                color: root.tint
                font.family: Config.font
                font.pixelSize: Config.iconSize
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: root.listening ? "Listening…"
                    : root.failed ? "Didn't catch that"
                    : Voice.text.startsWith("▶") || Voice.text === "stopped listening" ? Voice.text
                    : "“" + Voice.text + "”"
                color: Config.text
                font.family: Config.font
                font.pixelSize: Config.fontSize
                font.bold: root.listening
                width: Math.min(implicitWidth, 330)
                elide: Text.ElideRight
            }
            Text {   // what it heard, dim, when it didn't match
                anchors.verticalCenter: parent.verticalCenter
                visible: root.failed && Voice.text !== ""
                text: "“" + Voice.text + "”"
                color: Config.textDim
                font.family: Config.font
                font.pixelSize: Config.fontSize - 1
                width: Math.min(implicitWidth, 160)
                elide: Text.ElideRight
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: m => { if (m.button === Qt.RightButton) Voice.toggleMute(); else Voice.hide(); }
        }
    }
}
