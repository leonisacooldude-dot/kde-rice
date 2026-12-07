// Glow colour taken from Spotify's current album art (like Spotify's own background).
// ColorQuantizer only reads local files, so the cover is downloaded to the cache first.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

Singleton {
    id: root

    readonly property var player: Mpris.players.values.find(p => p.dbusName.toLowerCase().includes("spotify")) ?? null
    readonly property string artUrl: player?.trackArtUrl ?? ""

    property bool valid: false
    property color glow: "#f0b35a"   // wide spill
    property color core: "#ffcf80"   // bright edge halo

    readonly property string file: Quickshell.cachePath("spotify-art.jpg")

    onArtUrlChanged: {
        if (artUrl === "") { valid = false; return; }
        if (artUrl.startsWith("file://")) { quantizer.source = artUrl; return; }
        // Spotify covers: swap the 640px variant for the 64px one, it's all we need.
        download.url = artUrl.replace("ab67616d0000b273", "ab67616d00004851");
        download.running = true;
    }

    Process {
        id: download
        property string url
        command: ["curl", "-sfL", "--max-time", "10", "--create-dirs", "-o", root.file, url]
        // New query string each time so the quantizer re-runs on the overwritten file.
        onExited: code => { if (code === 0) quantizer.source = "file://" + root.file + "?" + Date.now(); }
    }

    ColorQuantizer {
        id: quantizer
        depth: 3            // 8 colours
        rescaleSize: 64
        onColorsChanged: root.pick(colors)
    }

    // Most vivid colour that isn't near black or white; then light/rich variants of it.
    function pick(colors) {
        let best = null, bestScore = -1;
        for (const c of colors) {
            const score = c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.5) * 1.6);
            if (score > bestScore) { best = c; bestScore = score; }
        }
        if (!best) return;
        const h = best.hslHue < 0 ? 0 : best.hslHue;
        const s = best.hslSaturation;
        glow = Qt.hsla(h, Math.min(1, s * 1.15 + 0.1), 0.55, 1);
        core = Qt.hsla(h, Math.min(1, s + 0.1), 0.75, 1);
        valid = true;
    }
}
