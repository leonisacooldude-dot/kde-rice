// The music player the bar shows (MPRIS), the media card's open state, and the current song's
// lyrics (scripts/lyrics.py → LRCLIB). Media pill: modules/Media.qml · card: MediaCard.qml.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import qs

Singleton {
    id: root

    // The one picked in the card (while it exists), else whatever is playing, else the first.
    property var pinned: null
    readonly property var player: {
        const ps = Mpris.players.values;
        if (pinned && ps.includes(pinned)) return pinned;
        return ps.find(p => p.isPlaying) ?? ps[0] ?? null;
    }

    // ── Card ──
    property bool open: false
    property bool closing: false      // plays the slide-up, then open = false
    property var screen: null
    property real rightX: 0           // right edge of the media pill, in screen pixels

    function show(screen, rightX) {
        root.screen = screen ?? Quickshell.screens.find(s => s.name === KWin.activeScreen) ?? Quickshell.screens[0];
        root.rightX = rightX || root.screen.width - Config.screenMargin;   // from IPC: right side
        closing = false;
        open = true;
    }
    function hide() { if (open) closing = true; }
    function toggle(screen, rightX) { open && !closing ? hide() : show(screen, rightX); }

    // ── Position ──
    // MPRIS position only updates when asked, so poke it while the card is open.
    Timer {
        running: root.open && (root.player?.isPlaying ?? false)
        interval: 100
        repeat: true
        onTriggered: root.player.positionChanged()
    }
    function fmt(s) {
        s = Math.max(0, Math.floor(s));
        const h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60, sec = s % 60;
        return (h ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(sec).padStart(2, "0");
    }

    // ── Lyrics ──
    property var lyrics: null         // {synced: [[t, line]...] | null, plain, instrumental}
    property string lyricsError: ""
    readonly property bool lyricsLoading: fetch.running
    readonly property string songKey: player ? `${player.trackArtist}\n${player.trackTitle}\n${player.trackAlbum}` : ""
    property string fetchedKey: ""

    // Fetch when the card opens or the song changes while it's open, or while the screen is locked
    // (for the lock screen's lyrics) (and the length is known,
    // since LRCLIB matches on it; Spotify sends title and length a moment apart).
    function want() {
        if (!Config.mediaLyrics || !(open || (LockData.locked && Config.lockScreenLyrics)) || !player || !player.trackTitle || songKey === fetchedKey) return;
        lyricsTimer.restart();
    }
    onSongKeyChanged: { lyrics = null; lyricsError = ""; want(); }
    onOpenChanged: want()
    Connections { target: LockData; function onLockedChanged() { root.want(); } }
    Timer {
        id: lyricsTimer
        interval: 250
        onTriggered: {
            const p = root.player;
            if (!p || !p.trackTitle) return;
            root.fetchedKey = root.songKey;
            fetch.key = root.songKey;
            fetch.command = ["python3", "-I", Quickshell.shellPath("scripts/lyrics.py"),
                             p.trackArtist ?? "", p.trackTitle ?? "", p.trackAlbum ?? "",
                             String(p.lengthSupported ? p.length : 0)];
            fetch.running = true;
        }
    }
    Process {
        id: fetch
        property string key
        stdout: StdioCollector {
            onStreamFinished: {
                if (fetch.key !== root.songKey) return;     // song changed meanwhile
                let d = null;
                try { d = JSON.parse(text); } catch (e) { root.lyricsError = "Couldn't read the lyrics"; return; }
                if (d.error) { root.lyricsError = d.error; root.fetchedKey = ""; return; }
                root.lyricsError = "";
                root.lyrics = d;
            }
        }
    }
    function retryLyrics() { fetchedKey = ""; lyricsError = ""; want(); }
}
