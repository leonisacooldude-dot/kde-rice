// Feeds the lock screen (~/.local/share/plasma/shells/qsbar.lockscreen): writes
// ~/.cache/qsbar/lockdata.qml with the current wallpaper, the wallpaper colours, the weather and
// 12/24h, so the lock screen looks like the desktop. The lock screen re-reads it every 5 minutes
// and whenever you wake it. Turn off with Config.lockScreenFollowsBar.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    readonly property string path: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/qsbar/lockdata.qml"
    readonly property var item: Wallpapers.allItems.find(w => w.id === Wallpapers.currentId) ?? null
    property string still: ""      // first frame of a video wallpaper (scripts/wallstill.sh)

    function url(p) {
        if (!p) return "";
        return "file://" + encodeURI(p).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }

    function build() {
        const it = root.item;
        let kind = "", source = "", still = "";
        if (it) {
            if (it.type === "video") { kind = "video"; source = url(it.media); still = url(root.still || it.preview); }
            else if (it.type === "image") { kind = "image"; source = url(it.media); }
            else { kind = "image"; source = url(it.preview); }   // scene / web: waywallen-only, use the preview
        }
        const w = Weather.data;
        const c = x => String(x);
        return {
            kind: kind, source: source, still: still,
            text: c(Theme.text), textDim: c(Theme.textDim), accent: c(Theme.accent), accentAlt: c(Theme.accentAlt),
            accentText: c(Theme.accentText), panelBg: c(Theme.panelBg), pillBorder: c(Theme.pillBorder),
            font: Config.font, use24h: Time.use24h,
            weather: w ? { glyph: Weather.glyph(w.now.icon, w.now.day), temp: w.now.temp, text: w.now.text,
                           place: w.place, hi: w.days[0].hi, lo: w.days[0].lo } : null,
        };
    }

    // Anything that changes -> write once things settle (Theme colours fade for 800 ms).
    function poke() { if (Config.lockScreenFollowsBar) writeTimer.restart(); }
    Timer {
        id: writeTimer
        interval: 1500
        onTriggered: {
            const text = "// Written by ~/.config/quickshell/services/LockData.qml for the lock screen.\n" +
                         "import QtQuick\nQtObject { readonly property var d: (" + JSON.stringify(root.build(), null, 1) + ") }\n";
            out.setText(text);
            // The login screen too (scripts/greeter.py; does nothing until greeter/install.sh has run).
            Quickshell.execDetached(["nice", "python3", "-I", Quickshell.shellPath("scripts/greeter.py"), JSON.stringify(root.build())]);
            // And Spotify (scripts/spotify-theme.py; does nothing unless Spicetify uses the Wallpaper theme).
            Quickshell.execDetached(["nice", "python3", "-I", Quickshell.shellPath("scripts/spotify-theme.py"), JSON.stringify(root.build())]);
        }
    }
    FileView { id: out; path: root.path; printErrors: false }

    // Video wallpaper -> its first frame, shown while the video starts.
    onItemChanged: {
        still = "";
        if (item && item.type === "video") {
            stillProc.command = ["sh", Quickshell.shellPath("scripts/wallstill.sh"), item.id, item.type, item.media, item.preview];
            stillProc.running = true;
        }
        poke();
    }
    Process {
        id: stillProc
        stdout: StdioCollector { onStreamFinished: { root.still = text.trim(); root.poke(); } }
    }

    // ── Lyrics for the lock screen (Config.lockScreenLyrics) ──
    // While the screen is locked the bar fetches the song's lyrics (services/Player.qml) and leaves
    // them in ~/.cache/qsbar/locklyrics.qml; the lock screen (LockLyrics.qml) shows them in time.
    property bool locked: false
    Process {
        id: lockWatch
        running: Config.lockScreenLyrics
        command: ["dbus-monitor", "--session", "type='signal',interface='org.freedesktop.ScreenSaver',member='ActiveChanged'"]
        property bool next: false
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("member=ActiveChanged")) { lockWatch.next = true; return; }
                if (lockWatch.next && line.includes("boolean")) { lockWatch.next = false; root.locked = line.includes("true"); }
            }
        }
    }
    readonly property string lyricsPath: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/qsbar/locklyrics.qml"
    function writeLyrics() {
        if (!Config.lockScreenLyrics) return;
        const p = Player.player, l = Player.lyrics;
        const d = { title: p?.trackTitle ?? "", artist: p?.trackArtist ?? "", synced: l?.synced ?? null };
        lyricsOut.setText("// Written by ~/.config/quickshell/services/LockData.qml for the lock screen.\n" +
                          "import QtQuick\nQtObject { readonly property var d: (" + JSON.stringify(d) + ") }\n");
    }
    FileView { id: lyricsOut; path: root.lyricsPath; printErrors: false }
    Connections { target: Player; function onLyricsChanged() { root.writeLyrics(); } }

    Connections { target: Theme; function onAccentChanged() { root.poke(); } function onPanelBgChanged() { root.poke(); } }
    Connections { target: Weather; function onDataChanged() { root.poke(); } }
    Connections { target: Time; function onUse24hChanged() { root.poke(); } }
    Component.onCompleted: poke()
}
