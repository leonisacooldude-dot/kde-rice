// Colour picker (copies hex to clipboard, shows a swatch) + region screenshot.
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.components
import qs.services

Pill {
    id: root
    padding: 3
    spacing: 2
    property string picked: ""
    property var barScreen: null   // set by Bar.qml

    IconButton {
        glyph: Config.iPicker
        onClicked: picker.running = true
    }

    Rectangle {   // divider
        width: 1; height: 14
        color: Config.pillBorder
        anchors.verticalCenter: parent.verticalCenter
    }

    // Last picked colour. Click to copy again.
    Item {
        implicitWidth: Config.pillHeight - 6
        implicitHeight: Config.pillHeight - 6
        Rectangle {
            anchors.centerIn: parent
            width: 12; height: 12; radius: 6
            color: root.picked || "transparent"
            border.color: root.picked ? Qt.rgba(1, 1, 1, 0.5) : Config.text
            border.width: 1.5
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.picked) Quickshell.execDetached(["wl-copy", root.picked])
        }
    }

    IconButton {
        glyph: Config.iScreenshot
        onClicked: Quickshell.execDetached(Config.cmdScreenshot)
    }

    // Wallpaper switcher (waywallen). Scroll = next/previous wallpaper.
    IconButton {
        glyph: Config.iWallpaper
        onClicked: Wallpapers.toggle(root.barScreen)
        onScrolled: w => w.angleDelta.y > 0 ? Wallpapers.previous() : Wallpapers.next()
    }

    // Study mode on/off (right click: the quiz card).
    IconButton {
        glyph: Config.iStudy
        color: Study.active ? Config.accent : Config.text
        onClicked: m => m.button === Qt.RightButton ? Quiz.toggle(root.barScreen) : Study.toggle()
    }

    // KWin's built-in picker; returns "(u) <argb>".
    Process {
        id: picker
        command: ["busctl", "--user", "call", "org.kde.KWin", "/ColorPicker", "org.kde.kwin.ColorPicker", "pick"]
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseInt(text.trim().split(/\s+/)[1]);
                if (isNaN(v)) return;
                root.picked = "#" + (v & 0xFFFFFF).toString(16).padStart(6, "0").toUpperCase();
                Quickshell.execDetached(["wl-copy", root.picked]);
            }
        }
    }
}
