// Synced lyrics above the music pill: the line before (dim), the line now (big), the line after (dim).
// The words come from ~/.cache/qsbar/locklyrics.qml, which the Quickshell bar writes while the screen
// is locked (services/LockData.qml, Config.lockScreenLyrics). Timing comes from the player itself.
import QtQuick
import QtQuick.Effects
import QtQml
import QtCore
import org.kde.plasma.private.mpris as Mpris

Item {
    id: root
    property color textColor
    property color dimColor
    property color accent
    property string fontName
    property bool dozing: false

    // ── The player (same one the music pill shows) ──
    Repeater {
        id: players
        model: Mpris.MultiplexerModel { }
        Item {
            required property var model
            readonly property var container: model.container
            readonly property string track: model.track ?? ""
            readonly property string artist: model.artist ?? ""
            readonly property bool playing: model.playbackStatus === Mpris.PlaybackStatus.Playing
            readonly property real position: container ? container.position : 0   // microseconds
            Component.onCompleted: root.player = this
            Component.onDestruction: if (root.player === this) root.player = null
        }
    }
    property var player: null
    readonly property bool playing: player?.playing ?? false

    // The player only reports its position when asked: ask every second, and count in between.
    property real basePos: 0          // seconds, at baseTime
    property real baseTime: 0
    property real now: 0              // seconds into the song
    Connections {
        target: root.player
        function onPositionChanged() { root.basePos = root.player.position / 1e6; root.baseTime = Date.now(); }
    }
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: root.player !== null && root.visible
        onTriggered: root.player?.container?.updatePosition()
    }
    Timer {
        interval: 100; repeat: true
        running: root.visible
        onTriggered: root.now = root.basePos + (root.playing ? (Date.now() - root.baseTime) / 1000 : 0)
    }

    // ── The words ──
    Loader {
        id: data
        property int rev: 0
        readonly property string file: StandardPaths.writableLocation(StandardPaths.GenericCacheLocation) + "/qsbar/locklyrics.qml"
        source: file + "?r=" + rev
    }
    readonly property var d: data.item ? data.item.d : null
    // Only if they're for this song (the bar may have been a moment behind).
    readonly property var lines: d && d.synced && player && d.title === player.track ? d.synced : []
    // New song: the bar needs a moment to fetch the words, so look again a few times.
    property int tries: 0
    Connections {
        target: root.player
        function onTrackChanged() { root.tries = 0; reread.restart(); }
    }
    Timer {
        id: reread
        interval: root.tries < 3 ? 1500 : 5000
        running: root.player !== null && root.lines.length === 0 && root.tries < 8
        repeat: true
        onTriggered: { data.rev++; root.tries++; }
    }

    readonly property int idx: {
        const t = now + 0.3, L = lines;
        let lo = 0, hi = L.length - 1, ans = -1;
        while (lo <= hi) {
            const mid = (lo + hi) >> 1;
            if (L[mid][0] <= t) { ans = mid; lo = mid + 1; } else hi = mid - 1;
        }
        return ans;
    }
    function lineAt(i) { return i >= 0 && i < lines.length ? lines[i][1] : ""; }

    visible: lines.length > 0
    width: 760
    height: col.implicitHeight
    opacity: dozing ? 0.65 : 1
    Behavior on opacity { NumberAnimation { duration: 2000 } }

    Column {
        id: col
        width: parent.width
        spacing: 6
        // A soft dark halo so the words read on bright wallpapers too.
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: "#000000"; shadowBlur: 1.0; shadowOpacity: 0.9; shadowScale: 1.02 }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.lineAt(root.idx - 1)
            color: root.textColor
            opacity: 0.6
            font.family: root.fontName
            font.pixelSize: 16
            style: Text.Raised; styleColor: "#80000000"
        }
        Text {
            id: current
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.WordWrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: root.idx < 0 ? "♪" : (root.lineAt(root.idx) || "♪")
            color: root.textColor
            font.family: root.fontName
            font.pixelSize: 26
            font.weight: Font.Bold
            style: Text.Raised; styleColor: "#a0000000"
            onTextChanged: pop.restart()
            SequentialAnimation {
                id: pop
                NumberAnimation { target: current; property: "opacity"; from: 0.25; to: 1; duration: 260; easing.type: Easing.OutQuad }
            }
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: root.lineAt(root.idx + 1)
            color: root.textColor
            opacity: 0.6
            font.family: root.fontName
            font.pixelSize: 16
            style: Text.Raised; styleColor: "#80000000"
        }
    }
}
