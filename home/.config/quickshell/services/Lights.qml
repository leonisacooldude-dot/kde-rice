// Tapo bulbs, through ~/hey-odysseus/lights.
//   Pill (modules/LightsPill.qml): reads the state file every lights command leaves behind.
//   Card (LightsCard.qml): while it's open, `lights serve` stays connected so the colour wheel is instant.
//   qs ipc call lights toggle   (also: card, open, close)
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property var bulbs: []              // {mac, name, on, bright, hue, sat, temp}
    property bool follow: false         // album colours (lights follow music)
    property string error: ""
    readonly property bool anyOn: bulbs.some(b => b.on)
    readonly property var lead: bulbs.find(b => b.on) ?? null
    readonly property color colour: lead ? bulbColour(lead) : Config.textDim

    // The card's colour wheel and sliders change these bulbs ([] = all of them).
    property var targets: []
    readonly property var targetBulbs: targets.length ? bulbs.filter(b => targets.includes(b.mac)) : bulbs
    function isTarget(mac) { return targets.length === 0 || targets.includes(mac); }
    function pick(mac) {   // click a bulb's name: only that one / add it / back to all
        if (targets.length === 0) targets = [mac];
        else if (targets.includes(mac)) targets = targets.filter(m => m !== mac);
        else targets = targets.concat([mac]);
        if (targets.length === bulbs.length) targets = [];
    }

    // ── Colours ──
    function kelvin(k) {   // 2500 K warm orange … 6500 K cool white (close enough for a swatch)
        const t = Math.max(0, Math.min(1, (k - 2500) / 4000));
        return Qt.rgba(1, 0.66 + 0.3 * t, 0.36 + 0.6 * t, 1);
    }
    function bulbColour(b) { return b.temp > 0 ? kelvin(b.temp) : Qt.hsva(b.hue / 360, b.sat / 100, 1, 1); }

    // ── State file (written by every `lights` command, the music follow and the lock watcher) ──
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
                                        + "/hey-odysseus/lights-state.json"
    function take(d) {
        if (d.error) root.error = d.error;
        if (d.bulbs) { root.bulbs = d.bulbs; root.follow = !!d.follow; }
    }
    FileView {
        path: root.statePath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: { if (!serve.running) try { root.take(JSON.parse(text())); } catch (e) {} }
    }

    // ── Card ──
    property bool open: false
    property bool closing: false
    property var screen: null
    property real rightX: 0
    readonly property bool live: serve.running && ready
    property bool ready: false

    function show(screen, rightX) {
        root.screen = screen ?? Quickshell.screens.find(s => s.name === KWin.activeScreen) ?? Quickshell.screens[0];
        root.rightX = rightX || root.screen.width - Config.screenMargin;
        closing = false;
        open = true;
        error = "";
        ready = false;
        serve.running = true;
    }
    function hide() { if (open) closing = true; }
    function closed() { open = false; closing = false; serve.running = false; ready = false; targets = []; }
    function toggleCard(screen, rightX) { open && !closing ? hide() : show(screen, rightX); }

    function send(op) { if (root.live) serve.write(JSON.stringify(op) + "\n"); }
    // Change the target bulbs. Shows it straight away; the bulbs follow a moment later.
    function set(fields, macs) {
        const m = macs ?? (targets.length ? targets : null);
        send(Object.assign({ op: "set", macs: m }, fields));
        bulbs = bulbs.map(b => {
            if (m && !m.includes(b.mac)) return b;
            const n = Object.assign({}, b);
            n.on = fields.on ?? true;
            if (n.on) {
                if (fields.bright) n.bright = fields.bright;
                if (fields.hue !== undefined) { n.hue = fields.hue; n.sat = fields.sat ?? 100; n.temp = 0; }
                else if (fields.temp) n.temp = fields.temp;
            }
            return n;
        });
        follow = false;   // like `lights`: changing the bulbs by hand stops the album colours
    }
    function setOne(mac, on) { set({ on: on }, [mac]); }
    function blink(mac) { send({ op: "blink", macs: [mac] }); }
    function rename(mac, name) { send({ op: "rename", macs: [mac], name: name }); }
    function setFollow(on) { follow = on; send({ op: "follow", on: on }); }

    // Without the card: one `lights` command at a time (the newest waits for the one running).
    property var queued: null
    function run(args) {
        if (cmd.running) { queued = args; return; }
        cmd.command = [Config.lightsCmd].concat(args);
        cmd.running = true;
    }
    function toggleAll() {
        if (root.live) set({ on: !anyOn }, null);
        else { bulbs = bulbs.map(b => Object.assign({}, b, { on: !anyOn })); run(["toggle"]); }
    }
    function scene(name) {
        if (root.live) { follow = false; sceneCmd.command = [Config.lightsCmd, "scene", name]; sceneCmd.running = true; }
        else run(["scene", name]);
    }
    // Scroll on the pill: brightness, settled for a moment before it's sent.
    property int scrollBright: -1
    function nudge(up) {
        const now = scrollBright >= 0 ? scrollBright : Math.max(...bulbs.filter(b => b.on).map(b => b.bright), 0);
        scrollBright = Math.max(1, Math.min(100, now + (up ? 1 : -1) * Config.lightsScrollStep));
        bulbs = bulbs.map(b => b.on ? Object.assign({}, b, { bright: root.scrollBright }) : b);
        scrollSend.restart();
    }
    Timer {
        id: scrollSend
        interval: 450
        onTriggered: {
            if (root.live) root.set({ bright: root.scrollBright }, null);
            else root.run(["bright", String(root.scrollBright)]);
            root.scrollBright = -1;
        }
    }

    Process {
        id: cmd
        onExited: if (root.queued) { const q = root.queued; root.queued = null; root.run(q); }
    }
    Process {
        id: sceneCmd   // the scene runs on its own connection, then the card asks the bulbs again
        onExited: root.send({ op: "refresh" })
    }
    Process {
        id: serve
        command: [Config.lightsCmd, "serve"]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let d = null;
                try { d = JSON.parse(line); } catch (e) { return; }
                root.take(d);
                if (d.bulbs) root.ready = true;
            }
        }
        onExited: (code) => { if (root.open && !root.ready && !root.error) root.error = "Couldn't reach the lights"; root.ready = false; }
    }
}
