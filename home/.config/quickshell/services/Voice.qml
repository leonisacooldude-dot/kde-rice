// Hey Odysseus (~/hey-odysseus): the voice-command service tells the bar what it's doing
// through `qs ipc call voice status ...` (see shell.qml). Shown by VoicePill in the middle of the bar.
// Muted = the file ~/.local/state/hey-odysseus/muted exists; the service closes the mic then.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root
    property string state: ""       // "" · listening · ok · fail
    property string text: ""
    property bool muted: false
    readonly property bool shown: state !== ""
    readonly property string muteFile: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
                                       + "/hey-odysseus/muted"

    function show(s, t) {
        state = s === "idle" ? "" : s;
        text = t ?? "";
        hideTimer.interval = s === "listening" ? 6500 : s === "fail" ? 2500 : 2200;
        hideTimer.restart();
    }
    function hide() { state = ""; }

    function setMuted(on) {
        muted = on;
        if (on) hide();
    }
    function toggleMute() {
        const on = !muted;
        setMuted(on);
        Quickshell.execDetached(["sh", "-c", on ? 'mkdir -p "${1%/*}" && touch "$1"' : 'rm -f "$1"', "sh", muteFile]);
    }

    Timer { id: hideTimer; onTriggered: root.state = "" }

    // Muted from before (e.g. after a restart)?
    Process {
        running: true
        command: ["test", "-e", root.muteFile]
        onExited: code => root.muted = code === 0
    }
}
