// Live KWin state (virtual desktops, active window, glow-app positions).
// KWin offers no Wayland protocol for this, so: load kwin/qsbar.js into KWin,
// and listen for the D-Bus calls it makes with dbus-monitor.
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property var desktops: []       // [{ id, name, windows }]
    property string current: ""     // id of the current desktop
    property string title: ""       // active window caption ("" = desktop)
    property string appClass: ""
    property string desktopFile: ""
    property string activeScreen: ""  // output name of KWin's active screen, e.g. "DP-1"
    property var glows: []          // [{ x, y, w, h, active }] in global coordinates
    readonly property int currentIndex: desktops.findIndex(d => d.id === current)

    function switchTo(id) {
        Quickshell.execDetached(["busctl", "--user", "set-property", "org.kde.KWin", "/VirtualDesktopManager",
                                 "org.kde.KWin.VirtualDesktopManager", "current", "s", id]);
    }

    // Bring an app's window to the front (e.g. "discord"). One-shot KWin script.
    function activateApp(cls) {
        Quickshell.execDetached(["sh", "-c",
            "out=\"$XDG_RUNTIME_DIR/qsbar-activate.js\";" +
            "sed \"s|__CLASS__|$2|\" \"$1\" > \"$out\" || exit 1;" +
            "B='busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting';" +
            "$B unloadScript s qsbar-activate >/dev/null; $B loadScript ss \"$out\" qsbar-activate >/dev/null && $B start",
            "sh", Quickshell.shellPath("kwin/activate.js"), JSON.stringify(String(cls).toLowerCase())]);
    }

    function switchBy(step) {
        const i = currentIndex + step;
        if (i >= 0 && i < desktops.length) switchTo(desktops[i].id);
    }

    // dbus-monitor prints a header line ("... member=state") then the string argument.
    property string lastMember: ""
    function handle(line) {
        const m = line.match(/ member=(\w+)/);
        if (m) { lastMember = m[1]; return; }
        const prefix = '   string "';
        if (!line.startsWith(prefix)) return;
        let s;
        try { s = JSON.parse(line.slice(prefix.length, -1)); } catch (e) { return; }
        if (lastMember === "glow") {
            glows = s;
        } else if (lastMember === "state") {
            desktops = s.desktops;
            current = s.current;
            title = s.title;
            appClass = s.appClass;
            desktopFile = s.desktopFile;
            activeScreen = s.screen ?? "";
        }
    }

    Process {
        id: monitor
        running: true
        command: ["dbus-monitor", "--session", "type='method_call',interface='local.qsbar.Bar'"]
        stdout: SplitParser { onRead: line => root.handle(line) }
        onStarted: loadDelay.restart()   // load the script once we're listening
        onExited: restart.start()
    }
    Timer { id: restart; interval: 2000; onTriggered: monitor.running = true }
    Timer { id: loadDelay; interval: 300; onTriggered: loader.running = true }

    // Fill in the glow app list, then (re)load the KWin script.
    // It sends the current state as soon as it starts.
    Process {
        id: loader
        command: ["sh", "-c",
            "out=\"$XDG_RUNTIME_DIR/qsbar-kwin.js\";" +
            "sed \"s|__GLOW_APPS__|$2|\" \"$1\" > \"$out\" || exit 1;" +
            "B='busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting';" +
            "$B unloadScript s qsbar >/dev/null; $B loadScript ss \"$out\" qsbar >/dev/null && $B start",
            "sh", Quickshell.shellPath("kwin/qsbar.js"), JSON.stringify(Config.glowApps)]
    }
}
