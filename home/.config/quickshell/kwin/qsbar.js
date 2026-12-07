// KWin script loaded by the Quickshell bar (services/KWin.qml).
// It reports KWin state as JSON strings over D-Bus:
//   state(json): desktops + active window, for the bar
//   glow(json):  where the "glow apps" are, for the window bloom
// Nobody owns "local.qsbar": the bar overhears the calls with dbus-monitor,
// so the calls themselves just fail quietly.

// Filled in from Config.glowApps when the bar loads this script.
const GLOW_APPS = __GLOW_APPS__;

function call(member, data) {
    callDBus("local.qsbar", "/bar", "local.qsbar.Bar", member, JSON.stringify(data));
}

// ── Bar state ───────────────────────────────────────────────────────────
function windowsOn(desktop) {
    return workspace.windowList().filter(w =>
        w.normalWindow && !w.skipTaskbar && !w.onAllDesktops &&
        w.desktops.some(d => d.id === desktop.id)).length;
}

function send() {
    const w = workspace.activeWindow;
    const real = w && w.normalWindow;
    call("state", {
        current: workspace.currentDesktop.id,
        desktops: workspace.desktops.map(d => ({ id: d.id, name: d.name, windows: windowsOn(d) })),
        title: real ? w.caption : "",
        appClass: real ? w.resourceClass : "",
        desktopFile: real ? w.desktopFileName : "",
        screen: workspace.activeScreen ? workspace.activeScreen.name : "",
    });
}

// ── Glow ────────────────────────────────────────────────────────────────
function wantsGlow(w) {
    const cls = (w.resourceClass + " " + w.resourceName).toLowerCase();
    return w.normalWindow && GLOW_APPS.some(a => cls.includes(a.toLowerCase()));
}

function onCurrentDesktop(w) {
    return w.onAllDesktops || w.desktops.some(d => d.id === workspace.currentDesktop.id);
}

function sendGlow() {
    call("glow", workspace.windowList()
        .filter(w => wantsGlow(w) && !w.minimized && !w.fullScreen && onCurrentDesktop(w))
        .map(w => {
            const g = w.frameGeometry;
            return { x: g.x, y: g.y, w: g.width, h: g.height, active: w.active,
                     cls: w.resourceClass.toLowerCase() };
        }));
}

// ── Wiring ──────────────────────────────────────────────────────────────
function watch(w) {
    w.captionChanged.connect(() => { if (w.active) send(); });
    w.desktopsChanged.connect(() => { send(); sendGlow(); });
    if (wantsGlow(w)) {
        w.frameGeometryChanged.connect(sendGlow);
        w.minimizedChanged.connect(sendGlow);
        w.fullScreenChanged.connect(sendGlow);
    }
}

workspace.windowList().forEach(watch);
workspace.windowAdded.connect(w => { watch(w); send(); sendGlow(); });
workspace.windowRemoved.connect(() => { send(); sendGlow(); });
workspace.windowActivated.connect(() => { send(); sendGlow(); });
workspace.currentDesktopChanged.connect(() => { send(); sendGlow(); });
workspace.desktopsChanged.connect(send);
send();
sendGlow();
