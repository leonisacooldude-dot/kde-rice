// Lock screen background: the desktop's current waywallen wallpaper.
//   video  -> plays the same file (muted, looped), its first frame shows until it starts
//   image  -> the picture (animated GIFs move)
//   scene / web (only waywallen can render those) -> their preview, often an animated GIF
// No lockdata.qml from the bar -> the lock-screen wallpaper from System Settings.
// While the password prompt is up it blurs and dims; while dozing (OLED care) it darkens.
import QtQuick
import QtQuick.Effects
import QtMultimedia

Item {
    id: bg
    property var data_: ({})
    property Item fallback: null
    property bool focused: false

    readonly property string kind: data_.kind ?? ""
    readonly property string src: data_.source ?? ""
    readonly property string still: data_.still ?? ""
    readonly property bool useFallback: kind === "" || src === ""

    property bool dozing: false       // OLED care: darker while nobody's looking
    property real focusAmt: focused ? 1 : 0
    Behavior on focusAmt { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
    property real dozeAmt: dozing ? 1 : 0
    Behavior on dozeAmt { NumberAnimation { duration: 2000; easing.type: Easing.InOutQuad } }

    Rectangle { anchors.fill: parent; color: "black" }

    Item {
        id: content
        anchors.fill: parent

        Item {
            id: fallbackHolder
            anchors.fill: parent
            visible: bg.useFallback
        }

        // Still: images, scene previews, and the first frame of a video until it plays.
        AnimatedImage {
            id: pic
            anchors.fill: parent
            visible: !bg.useFallback && !(bg.kind === "video" && video.showing)
            source: bg.useFallback ? "" : (bg.kind === "video" ? bg.still : bg.src)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            smooth: true
            playing: visible
        }

        MediaPlayer {
            id: player
            source: bg.kind === "video" ? bg.src : ""
            loops: MediaPlayer.Infinite
            videoOutput: video
            // no audioOutput: silent
            onSourceChanged: if (source != "") play()
            Component.onCompleted: if (source != "") play()
        }
        VideoOutput {
            id: video
            readonly property bool showing: player.playbackState === MediaPlayer.PlayingState && player.position > 150
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectCrop
            visible: bg.kind === "video"
            opacity: showing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 400 } }
        }

        layer.enabled: bg.focusAmt > 0.001 || bg.dozeAmt > 0.001
        layer.effect: MultiEffect {
            blurEnabled: bg.focusAmt > 0.001
            blur: bg.focusAmt
            blurMax: 56
            brightness: -0.18 * bg.focusAmt - 0.4 * bg.dozeAmt
            saturation: -0.1 * bg.focusAmt
        }
    }

    // Soft shade at the bottom so the pills read on bright wallpapers.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: parent.height * 0.3
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 0.45) }
        }
    }

    function adoptFallback() {
        if (!fallback) return;
        fallback.parent = fallbackHolder;
        fallback.anchors.fill = fallbackHolder;
        fallback.visible = Qt.binding(() => bg.useFallback);
    }
    onFallbackChanged: adoptFallback()
    Component.onCompleted: adoptFallback()
}
