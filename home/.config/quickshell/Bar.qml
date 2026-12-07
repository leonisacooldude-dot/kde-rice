// The floating top bar (one per monitor).
//   left:   launcher · clock · tools · window title (fills the gap)
//   centre: workspaces (a new notification, or Hey Odysseus, shows here for a few seconds)
//   right:  media · tray · status
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.modules

PanelWindow {
    id: bar
    required property ShellScreen modelData
    screen: modelData

    anchors { top: true; left: true; right: true }
    margins { top: Config.screenMargin; left: Config.screenMargin; right: Config.screenMargin }
    implicitHeight: Config.barHeight
    exclusionMode: ExclusionMode.Auto
    color: "transparent"

    WlrLayershell.namespace: "qsbar"
    WlrLayershell.layer: WlrLayer.Top
    BackgroundEffect.blurRegion: Config.blur && frame.opacity > 0.6 ? blurShape : null
    Region { id: blurShape; item: bg; radius: Config.barRadius }

    // ── OLED care ──
    // Drift: the visible bar sits 4 px narrower and 2 px shorter than its window and steps around inside
    // it every 3 minutes, so its edges and text never stay on the same pixels. The window itself never
    // moves, so other windows don't get resized.
    property int driftStep: 0
    readonly property var driftXs: [2, 3, 4, 3, 2, 1, 0, 1]
    readonly property var driftYs: [1, 2, 1, 0, 1, 0]
    readonly property int driftX: Config.oledBarDrift ? driftXs[driftStep % driftXs.length] : 2
    readonly property int driftY: Config.oledBarDrift ? driftYs[driftStep % driftYs.length] : 1
    Timer { interval: 180000; running: Config.oledBarDrift; repeat: true; onTriggered: bar.driftStep++ }
    // Dim: no keyboard/mouse for a while (even with a video playing) -> fade the bar right down.
    IdleMonitor {
        id: idle
        enabled: Config.oledBarDimAfter > 0
        timeout: Math.max(1, Config.oledBarDimAfter)
        respectInhibitors: false
    }

    // Test-only: QSBAR_SHOT=/path.png saves a screenshot of the bar and quits.
    readonly property string shotPath: Quickshell.env("QSBAR_SHOT") ?? ""
    Item {
    id: frame
    anchors.fill: parent
    opacity: idle.isIdle ? Config.oledBarDimOpacity : 1
    Behavior on opacity { NumberAnimation { duration: idle.isIdle ? 1500 : 250; easing.type: Easing.InOutQuad } }
    Rectangle {
        visible: bar.shotPath !== ""
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: "#121c14" }
            GradientStop { position: 0.5; color: "#0b0d0d" }
            GradientStop { position: 1; color: "#161f1c" }
        }
    }
    Timer {
        running: bar.shotPath !== ""
        interval: 4000
        onTriggered: frame.grabToImage(r => { r.saveToFile(bar.shotPath); Qt.quit(); })
    }

    Rectangle {
        id: bg
        x: bar.driftX
        y: bar.driftY
        width: parent.width - 4
        height: parent.height - 2
        radius: Config.barRadius
        color: Config.barBg
        border.color: Config.barBorder
        border.width: 1
        // Left-to-right colours of the wallpaper (see Theme.qml).
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: Theme.stop0 }
            GradientStop { position: 0.25; color: Theme.stop1 }
            GradientStop { position: 0.5; color: Theme.stop2 }
            GradientStop { position: 0.75; color: Theme.stop3 }
            GradientStop { position: 1.0; color: Theme.stop4 }
        }

        Row {
            id: left
            spacing: Config.gap
            anchors.left: parent.left
            anchors.leftMargin: Config.barPadding
            anchors.verticalCenter: parent.verticalCenter
            Launcher {}
            Clock { barScreen: bar.modelData }
            Tools { barScreen: bar.modelData }
            StudyPill { barScreen: bar.modelData }
        }

        WindowTitle {
            anchors.left: left.right
            anchors.right: workspaces.left
            anchors.margins: Config.gap
            anchors.verticalCenter: parent.verticalCenter
        }

        Workspaces {
            id: workspaces
            anchors.centerIn: parent
            opacity: notifPill.shown || voicePill.shown ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 150 } }
            WeatherIcon { barScreen: bar.modelData }
        }
        NotifPill {
            id: notifPill
            anchors.centerIn: parent
            barScreen: bar.modelData
            hidden: voicePill.shown
        }
        VoicePill {
            id: voicePill
            anchors.centerIn: parent
        }

        Row {
            spacing: Config.gap
            anchors.right: parent.right
            anchors.rightMargin: Config.barPadding
            anchors.verticalCenter: parent.verticalCenter
            Media { barScreen: bar.modelData }
            LightsPill { barScreen: bar.modelData }
            Tray {}
            VoiceMuted {}
            NotifBell { barScreen: bar.modelData }
            Status {}
        }
    }
    }  // frame
}
