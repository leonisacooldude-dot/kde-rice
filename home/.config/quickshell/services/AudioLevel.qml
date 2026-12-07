// What the music sounds like right now, from cava (scripts/cava-glow.conf: 24 bands, 50 fps, taken from
// the speakers' output). Used by the Spotify glow (Glow.qml) and the visualiser in the media pill.
// cava only runs while something is playing and one of them is switched on in Config.qml.
//   bars:  24 values 0-1, bass on the left
//   level: 0-1, overall loudness (fast up, slow down)
//   kick:  0-1, jumps to 1 on a bass hit and fades out
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property bool spotifyPlaying: ArtColor.player?.isPlaying ?? false
    readonly property bool active: (Config.glowReactive && spotifyPlaying) ||
                                   (Config.mediaVisualiser && (Player.player?.isPlaying ?? false))
    property var bars: []
    property real level: 0
    property real kick: 0

    property real bassAvg: 0        // slow average of the bass, to spot hits above it
    property real lastKick: 0

    function frame(line) {
        const v = line.split(";").filter(s => s !== "").map(n => Number(n) / 100);
        if (v.length < 24) return;
        bars = v;
        const bass = Math.max(v[0], v[1], v[2], v[3]);
        let sum = 0;
        for (const x of v) sum += x;
        const all = sum / v.length;

        // Loudness: rise fast, fall gently so it breathes rather than flickers.
        const target = Math.min(1, all * 1.6);
        level += (target - level) * (target > level ? 0.45 : 0.08);

        // Kick: bass well above its recent average, at most ~6 per second.
        const now = Date.now();
        if (bass > bassAvg * 1.35 + 0.12 && now - lastKick > 160) {
            kick = Math.min(1, 0.55 + bass * 0.6);
            lastKick = now;
        } else {
            kick *= 0.86;
        }
        bassAvg += (bass - bassAvg) * 0.06;
    }

    onActiveChanged: if (!active) { bars = []; level = 0; kick = 0; bassAvg = 0; }

    Process {
        running: root.active
        command: ["cava", "-p", Quickshell.shellPath("scripts/cava-glow.conf")]
        stdout: SplitParser { onRead: line => root.frame(line) }
    }
}
