// Colours that follow the current waywallen wallpaper.
// scripts/palette.py samples the wallpaper preview in vertical strips (left -> right)
// plus its most vivid colours; this turns them into the bar's gradient and palette.
// Falls back to the campfire colours in Config.fallback.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

Singleton {
    id: root

    readonly property var fb: Config.fallback
    property var pal: null   // { strips: [...], accent, accent2 } from palette.py
    readonly property bool live: Config.themeFollowsWallpaper && pal !== null

    // ── Helpers ──
    function hue(c) { return c.hslHue < 0 ? 0 : c.hslHue; }
    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
    // A wallpaper colour turned into a dark, see-through gradient stop.
    function stop(hex) {
        const c = Qt.color(hex);
        return Qt.hsla(hue(c), clamp(c.hslSaturation * 1.3, 0, 0.8), clamp(c.hslLightness * 0.58, 0.08, 0.27), Config.barOpacity);
    }
    readonly property color accentSrc: live ? Qt.color(pal.accent) : fb.accent
    readonly property color avgSrc: {
        if (!live) return fb.text;
        let r = 0, g = 0, b = 0;
        for (const s of pal.strips) { const c = Qt.color(s); r += c.r; g += c.g; b += c.b; }
        const n = pal.strips.length;
        return Qt.rgba(r / n, g / n, b / n, 1);
    }
    readonly property real accentHue: hue(accentSrc)

    // ── Gradient stops for the bar background, left -> right ──
    property color stop0: live ? stop(pal.strips[0]) : fb.barBg
    property color stop1: live ? stop(pal.strips[1]) : fb.barBg
    property color stop2: live ? stop(pal.strips[2]) : fb.barBg
    property color stop3: live ? stop(pal.strips[3]) : fb.barBg
    property color stop4: live ? stop(pal.strips[4]) : fb.barBg

    // ── Palette ──
    property color barBg: live ? stop(pal.strips[2]) : fb.barBg
    property color panelBg: live ? Qt.hsla(hue(avgSrc), clamp(avgSrc.hslSaturation, 0, 0.45), 0.07, 0.95) : fb.panelBg
    property color barBorder: live ? Qt.hsla(accentHue, 0.4, 0.75, 0.15) : fb.barBorder
    property color pillBg: live ? Qt.rgba(1, 1, 1, 0.06) : fb.pillBg
    property color pillBorder: live ? Qt.hsla(accentHue, 0.35, 0.8, 0.22) : fb.pillBorder
    property color hover: live ? Qt.hsla(accentHue, 0.6, 0.65, 0.18) : fb.hover
    property color text: live ? Qt.hsla(hue(avgSrc), 0.3, 0.92, 1) : fb.text
    property color textDim: live ? Qt.hsla(hue(avgSrc), 0.15, 0.64, 1) : fb.textDim
    property color accent: live ? Qt.hsla(accentHue, clamp(accentSrc.hslSaturation, 0.45, 0.9), clamp(accentSrc.hslLightness, 0.62, 0.74), 1) : fb.accent
    property color accentAlt: live ? Qt.hsla(hue(Qt.color(pal.accent2)), clamp(Qt.color(pal.accent2).hslSaturation, 0.4, 0.85), 0.6, 1) : fb.accentAlt
    property color accentText: live ? Qt.hsla(accentHue, 0.5, 0.1, 1) : fb.accentText

    // Fade between wallpapers instead of snapping.
    Behavior on stop0 { ColorAnimation { duration: 800 } }
    Behavior on stop1 { ColorAnimation { duration: 800 } }
    Behavior on stop2 { ColorAnimation { duration: 800 } }
    Behavior on stop3 { ColorAnimation { duration: 800 } }
    Behavior on stop4 { ColorAnimation { duration: 800 } }
    Behavior on barBg { ColorAnimation { duration: 800 } }
    Behavior on panelBg { ColorAnimation { duration: 800 } }
    Behavior on barBorder { ColorAnimation { duration: 800 } }
    Behavior on pillBorder { ColorAnimation { duration: 800 } }
    Behavior on hover { ColorAnimation { duration: 800 } }
    Behavior on text { ColorAnimation { duration: 800 } }
    Behavior on textDim { ColorAnimation { duration: 800 } }
    Behavior on accent { ColorAnimation { duration: 800 } }
    Behavior on accentAlt { ColorAnimation { duration: 800 } }
    Behavior on accentText { ColorAnimation { duration: 800 } }

    // ── Sample the wallpaper whenever it changes ──
    readonly property string preview: Wallpapers.currentPreview
    onPreviewChanged: sample(preview)

    // kitty, the KDE title bars, Dolphin and the Plasma panel follow too.
    onPalChanged: {
        if (!pal) return;
        if (Config.kittyFollowsWallpaper)
            Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/kitty_theme.py"), JSON.stringify(pal)]);
        if (Config.titlebarFollowsWallpaper) {
            const args = ["python3", "-I", Quickshell.shellPath("scripts/kde_theme.py"), JSON.stringify(pal)];
            if (Config.dolphinFollowsWallpaper) args.push("--dolphin=" + Config.dolphinOpacity);
            if (Config.panelFollowsWallpaper) args.push("--panel");
            Quickshell.execDetached(args);
        }
    }

    property string pending: ""
    function sample(path) {
        if (path === "" || !Config.themeFollowsWallpaper) return;
        if (sampler.running) { pending = path; return; }   // newest one wins
        sampler.command = ["python3", "-I", Quickshell.shellPath("scripts/palette.py"), path, "5"];
        sampler.running = true;
    }

    Process {
        id: sampler
        onExited: if (root.pending !== "") { const p = root.pending; root.pending = ""; root.sample(p); }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const p = JSON.parse(text);
                    if (p.strips && p.strips.length === 5) root.pal = p;
                } catch (e) {}
            }
        }
    }
}
