// waywallen wallpapers: the list (read-only from its database) and switching (its D-Bus API).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property var allItems: []         // [{ id, name, type, preview, media, rating, builtin }]
    readonly property var items: allItems.filter(r => Config.wallpaperShowMature || r.rating !== "Mature")
    property string currentId: ""
    readonly property string currentPreview: allItems.find(w => w.id === currentId)?.preview ?? ""
    property bool pickerOpen: false
    property var pickerScreen: null   // which monitor the picker opens on

    readonly property string db: Quickshell.env("HOME") + "/.var/app/org.waywallen.waywallen/data/waywallen/waywallen-v2.db"
    readonly property var daemon: ["busctl", "--user", "call", "org.waywallen.waywallen.Daemon",
                                   "/org/waywallen/waywallen/Daemon", "org.waywallen.waywallen.Daemon1"]

    // screen: the bar's screen when clicked; otherwise KWin's active screen (for shortcuts).
    function open(screen) {
        pickerScreen = screen
            ?? Quickshell.screens.find(s => s.name === KWin.activeScreen)
            ?? Quickshell.screens[0];
        refresh();
        pickerOpen = true;
    }
    function close() { pickerOpen = false; }
    function toggle(screen) { pickerOpen ? close() : open(screen); }

    function refresh() { list.running = true; current.running = true; }
    // Switch with a transition (WallpaperTransition.qml), unless it's off or one is already running.
    function apply(id) {
        const w = allItems.find(x => x.id === id);
        if (Config.wallpaperTransition === "none" || !w || swapStage !== "" || id === currentId) {
            applyNow(id);
            return;
        }
        swapId = id;
        still.command = ["sh", Quickshell.shellPath("scripts/wallstill.sh"), w.id, w.type, w.media, w.preview];
        still.running = true;
        swapStage = "load";
        swapGuard.restart();
    }
    function applyNow(id) {
        currentId = id;   // optimistic; confirmed below
        Quickshell.execDetached(daemon.concat(["ApplyById", "s", id]));
        confirm.restart();
    }
    // Next = a random one (waywallen's own queue is on shuffle too); previous = the one before.
    function next() { shuffle(); }
    function previous() {
        const h = history.filter(id => id !== currentId);
        if (h.length) { history = h.slice(0, -1); apply(h[h.length - 1]); }
    }
    property var history: []

    // ── Transition: load a still of the new wallpaper, reveal it over the old one, then switch
    // underneath it and fade the still away. The overlay windows follow swapStage.
    property string swapStage: ""     // "", load, reveal, hold, fade
    property string swapId: ""
    property string swapStill: ""
    property int swapMode: 0          // index into the shader's modes (see wallswap.frag)
    property real swapAngle: 0
    property real swapOriginX: 0.5
    property real swapOriginY: 0.5
    readonly property var swapModes: ["grow", "outer", "wipe", "wave", "dots", "pixels", "slide"]

    Process {
        id: still
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p === "" || root.swapStage !== "load") { root.swapAbort(); return; }
                let name = root.forceTransition || Config.wallpaperTransition;
                root.forceTransition = "";
                if (!root.swapModes.includes(name)) {   // "random"
                    const pool = Config.wallpaperTransitionRandom;
                    name = pool[Math.floor(Math.random() * pool.length)];
                }
                root.swapMode = root.swapModes.indexOf(name);
                root.swapAngle = name === "slide" ? Math.floor(Math.random() * 4) * Math.PI / 2
                                                  : Math.random() * 2 * Math.PI;
                root.swapOriginX = 0.2 + Math.random() * 0.6;
                root.swapOriginY = 0.2 + Math.random() * 0.6;
                root.swapStill = "file://" + p;
            }
        }
    }
    // Try one transition by name, on a random wallpaper:  qs ipc call wallpaper transition dots
    property string forceTransition: ""
    function tryTransition(name) {
        if (!swapModes.includes(name)) return "unknown transition: " + name + " (try: " + swapModes.join(", ") + ")";
        if (swapStage !== "") return "busy, try again in a second";
        forceTransition = name;
        shuffle();
        return "showing " + name;
    }
    // Every transition in turn, each named in a notification:  qs ipc call wallpaper demo
    property var demoQueue: []
    function demo() {
        demoQueue = swapModes.slice();
        demoTimer.restart();
        demoTimer.triggered();
        return "showing all " + swapModes.length + ": " + swapModes.join(", ");
    }
    Timer {
        id: demoTimer
        interval: Config.wallpaperTransitionMs + Config.wallpaperTransitionHoldMs + Config.wallpaperTransitionFadeMs + 2500
        repeat: true
        onTriggered: {
            if (root.demoQueue.length === 0) { stop(); return; }
            if (root.swapStage !== "") return;   // still busy: next tick
            const name = root.demoQueue[0];
            const n = root.swapModes.length - root.demoQueue.length + 1;
            root.demoQueue = root.demoQueue.slice(1);
            Quickshell.execDetached(["notify-send", "-a", "Wallpaper", "-t", "3000",
                                     "Transition " + n + "/" + root.swapModes.length + ": " + name]);
            root.tryTransition(name);
        }
    }

    // An overlay calls this once its picture has loaded.
    function swapReady() {
        if (swapStage !== "load") return;
        swapStage = "reveal";
        swapTimer.interval = Config.wallpaperTransitionMs;
        swapTimer.restart();
    }
    function swapAbort() {   // couldn't get a picture: just switch
        if (swapStage === "") return;
        const id = swapId;
        swapStage = ""; swapStill = ""; swapTimer.stop(); swapGuard.stop();
        if (id !== "") applyNow(id);
    }
    Timer { id: swapGuard; interval: 3000; onTriggered: if (root.swapStage === "load") root.swapAbort() }
    Timer {
        id: swapTimer
        onTriggered: {
            if (root.swapStage === "reveal") {         // the still covers the screen: switch under it
                root.applyNow(root.swapId);
                root.swapStage = "hold";
                interval = Config.wallpaperTransitionHoldMs;
                restart();
            } else if (root.swapStage === "hold") {    // the real one is playing: fade the still out
                root.swapStage = "fade";
                interval = Config.wallpaperTransitionFadeMs + 50;
                restart();
            } else {
                root.swapStage = ""; root.swapStill = ""; root.swapId = "";
            }
        }
    }

    // ── Shuffle: a random wallpaper every Config.wallpaperShuffleMinutes ──
    // Draws from a shuffled "bag", so every wallpaper shows once before any repeats.
    property var bag: []
    function shuffle() {
        if (bag.length === 0) {
            bag = items.filter(w => !(Config.wallpaperShuffleSkipDefaults && w.builtin)
                                 && !(Config.wallpaperShuffleSkipImages && w.type === "image")).map(w => w.id);
            for (let i = bag.length - 1; i > 0; i--) {   // Fisher-Yates
                const j = Math.floor(Math.random() * (i + 1));
                [bag[i], bag[j]] = [bag[j], bag[i]];
            }
        }
        const valid = new Set(items.map(w => w.id));
        let id = "";
        while (bag.length && (id === "" || id === currentId || !valid.has(id))) id = bag.pop();
        if (id !== "" && id !== currentId && valid.has(id)) apply(id);
        list.running = true;   // pick up new/removed wallpapers for next time
    }
    Timer {
        id: shuffleTimer
        running: Config.wallpaperShuffle
        repeat: true
        interval: Config.wallpaperShuffleMinutes * 60 * 1000
        onTriggered: root.shuffle()
    }
    // Any change (picker, tray, shuffle) starts a fresh hour.
    // Also remembers the order, for previous().
    onCurrentIdChanged: {
        if (shuffleTimer.running) shuffleTimer.restart();
        if (currentId !== "" && history[history.length - 1] !== currentId)
            history = history.concat([currentId]).slice(-30);
    }

    Timer { id: confirm; interval: 600; onTriggered: current.running = true }

    // Preview paths are stored relative to their library folder (images use the file itself).
    Process {
        id: list
        command: ["sqlite3", "-readonly", "-json", "file:" + root.db + "?mode=ro",
            "select i.id, i.display_name as name, i.type, coalesce(i.content_rating, '') as rating, " +
            "i.path like '%/projects/defaultprojects/%' as builtin, " +
            "case when coalesce(i.preview_path, i.path) like '/%' then coalesce(i.preview_path, i.path) " +
            "     else l.path || '/' || coalesce(i.preview_path, i.path) end as preview, " +
            "case when i.path like '/%' then i.path else l.path || '/' || i.path end as media " +
            "from item i join library l on l.id = i.library_id " +
            "where i.hidden = 0 " +
            "order by i.type = 'image', i.display_name collate nocase"]
        stdout: StdioCollector {
            onStreamFinished: {
                let rows = [];
                try { rows = JSON.parse(text || "[]"); } catch (e) { return; }
                root.allItems = rows.map(r => ({ id: String(r.id), name: r.name, type: r.type, preview: r.preview, media: r.media, rating: r.rating, builtin: r.builtin === 1 }));
            }
        }
    }

    Process {
        id: current
        command: ["busctl", "--user", "get-property", "org.waywallen.waywallen.Daemon",
                  "/org/waywallen/waywallen/Daemon", "org.waywallen.waywallen.Daemon1", "CurrentWallpaperId"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.match(/"([^"]*)"/);   // s "58"
                if (m) root.currentId = m[1];
            }
        }
    }

    Component.onCompleted: refresh()   // the bar's colours need the current wallpaper at startup

    // Notice wallpaper changes made elsewhere (waywallen's rotation, tray, its own UI).
    Process {
        running: true
        command: ["dbus-monitor", "--session",
            "type='signal',interface='org.freedesktop.DBus.Properties',member='PropertiesChanged',path='/org/waywallen/waywallen/Daemon'"]
        stdout: SplitParser { onRead: line => { if (line.includes("CurrentWallpaperId")) confirm.restart(); } }
    }
}
