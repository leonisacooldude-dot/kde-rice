// Wallpaper transition overlay (one per screen). Sits just above the wallpaper and below every
// window, ignores the mouse, and only exists while a switch is happening (Wallpapers.swapStage).
// It reveals a still of the new wallpaper with shaders/wallswap.frag, then fades it into the live one.
import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services

PanelWindow {
    id: win
    required property ShellScreen modelData
    screen: modelData

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}                       // click-through
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "qsbar-wallswap"

    readonly property string stage: Wallpapers.swapStage

    Image {
        id: pic
        source: Wallpapers.swapStill
        visible: false                     // only used as the shader's texture
        asynchronous: true
        cache: false
        smooth: true
        sourceSize.width: Math.max(win.width, 1)
        onStatusChanged: if (status === Image.Ready) Wallpapers.swapReady()
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/wallswap.frag.qsb")

        property variant source: pic
        property real progress: 0
        property real mode: Wallpapers.swapMode
        property real aspect: width / Math.max(height, 1)
        property real imgAspect: pic.implicitWidth / Math.max(pic.implicitHeight, 1)
        property real angle: Wallpapers.swapAngle
        property real cells: Config.wallpaperTransitionCells
        property real pxH: Math.max(height, 1)
        property real originX: Wallpapers.swapOriginX
        property real originY: Wallpapers.swapOriginY

        NumberAnimation on progress {
            id: reveal
            running: false
            from: 0; to: 1
            duration: Config.wallpaperTransitionMs
            easing.type: Easing.InOutCubic
        }

        opacity: win.stage === "fade" ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: Config.wallpaperTransitionFadeMs; easing.type: Easing.InOutQuad } }
    }

    onStageChanged: {
        if (stage === "load") {
            reveal.stop();
            fx.progress = 0;
        } else if (stage === "reveal") {
            reveal.restart();
        }
    }
    Component.onCompleted: if (stage === "reveal") reveal.restart()
}
