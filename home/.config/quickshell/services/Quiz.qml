// Quiz card (QuizCard.qml): one question at a time from your own notes (scripts/quiz.py).
// Write your answer, the local model marks it against your note, you rate how well you knew it.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property bool open: false
    property bool closing: false
    property var screen: null

    property var card: null           // the note: question, answer, topic, confidence, left (how many due)…
    property string stage: "loading"  // loading | ask | marking | marked | none | error
    property var result: null         // {verdict, feedback, confidence}
    property string error: ""
    property var done: []             // notes answered this time (so they don't come back)
    property int count: 0
    readonly property bool ai: Config.studyOllama !== ""

    function show(screen) {
        root.screen = screen ?? Quickshell.screens.find(s => s.name === KWin.activeScreen) ?? Quickshell.screens[0];
        closing = false;
        open = true;
        done = [];
        count = 0;
        next();
    }
    function hide() { if (open) closing = true; }
    function toggle(screen) { open && !closing ? hide() : show(screen); }

    function helper(args) { return ["python3", "-I", Quickshell.shellPath("scripts/quiz.py")].concat(args); }

    function next() {
        stage = "loading";
        result = null;
        error = "";
        nextProc.command = helper(["next", Config.studyVault].concat(done));
        nextProc.running = true;
    }
    function mark(answer) {
        if (!card) return;
        if (!ai || !answer.trim()) { result = null; stage = "marked"; return; }   // no AI / blank: just show the note
        stage = "marking";
        markProc.command = helper(["grade", Config.studyVault, card.path, Config.studyOllama, Config.studyModel, answer]);
        markProc.running = true;
    }
    function reveal() { result = null; stage = "marked"; }
    function rate(n) {
        if (!card || rateProc.running) return;
        done = done.concat([card.path]);
        count++;
        rateProc.command = helper(["rate", Config.studyVault, card.path, String(n)]);
        rateProc.running = true;
    }
    function skip() { if (card) { done = done.concat([card.path]); next(); } }

    function parse(text) {
        try { return JSON.parse(text); } catch (e) { return { error: "Couldn't read the helper's answer" }; }
    }
    Process {
        id: nextProc
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                if (d.error) { root.error = d.error; root.stage = "error"; return; }
                if (d.none) { root.card = null; root.stage = "none"; return; }
                root.card = d;
                root.stage = "ask";
            }
        }
    }
    Process {
        id: markProc
        stdout: StdioCollector {
            onStreamFinished: {
                const d = root.parse(text);
                if (root.stage !== "marking") return;
                if (d.error) { root.error = "Couldn't mark it (" + d.error + "), so compare with your note:"; root.result = null; }
                else root.result = d;
                root.stage = "marked";
            }
        }
    }
    Process {
        id: rateProc
        onExited: root.next()
    }
}
