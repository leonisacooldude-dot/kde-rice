// Study mode: a focus timer with breaks, plus the desktop side in scripts/study.py
// (Study desktop, Obsidian, lights, playlist, Study log). Settings: Config.study*.
//   qs ipc call study toggle   (also: start, stop, pause, skip, quiz)
pragma Singleton
import QtQuick
import Quickshell
import qs

Singleton {
    id: root

    property bool active: false
    property bool paused: false
    property string phase: "focus"    // focus | break
    property int left: 0              // seconds left in this part
    property int total: 1             // seconds this part lasts (for the progress line)
    property int blocks: 0            // focus blocks finished
    property int focusSecs: 0         // time spent focusing, for the Study log
    property string began: ""
    property bool dndBefore: false

    function settings(extra) {
        return JSON.stringify(Object.assign({
            vault: Config.studyVault, vaultName: Config.studyVaultName, ownDesktop: Config.studyOwnDesktop,
            lights: Config.studyLights, focusScene: Config.studyFocusScene, breakScene: Config.studyBreakScene,
            playlist: Config.studyPlaylist, open: Config.studyOpen }, extra ?? {}));
    }
    function helper(args) {
        Quickshell.execDetached(["python3", "-I", Quickshell.shellPath("scripts/study.py")].concat(args));
    }

    function start() {
        if (active) return;
        paused = false;
        phase = "focus";
        blocks = 0;
        focusSecs = 0;
        total = left = Config.studyFocusMinutes * 60;
        began = Qt.formatTime(new Date(), "hh:mm");
        dndBefore = Notifs.dnd;
        Notifs.dnd = true;
        active = true;
        helper(["start", settings()]);
    }
    function stop() {
        if (!active) return;
        active = false;
        Notifs.dnd = dndBefore;
        Quiz.hide();
        helper(["stop", settings({ minutes: Math.round(focusSecs / 60), blocks: blocks, began: began })]);
    }
    function toggle() { active ? stop() : start(); }
    function togglePause() { if (active) paused = !paused; }
    function skip() { if (active) next(); }

    function next() {
        if (phase === "focus") {
            blocks++;
            phase = "break";
            const long = Config.studyLongBreakEvery > 0 && blocks % Config.studyLongBreakEvery === 0;
            total = left = (long ? Config.studyLongBreakMinutes : Config.studyBreakMinutes) * 60;
        } else {
            phase = "focus";
            total = left = Config.studyFocusMinutes * 60;
        }
        helper(["phase", phase, settings()]);
        if (Config.studySound)
            Quickshell.execDetached(["pw-play", "/usr/share/sounds/freedesktop/stereo/complete.oga"]);
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.active && !root.paused
        onTriggered: {
            if (root.phase === "focus") root.focusSecs++;
            if (--root.left <= 0) root.next();
        }
    }

    function fmt(s) { return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0"); }
}
