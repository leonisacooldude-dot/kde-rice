// Weather for the weather card (WeatherCard.qml). Data: scripts/weather.py (Open-Meteo, free, no key).
// Open it with `qs ipc call weather open` (also: close, toggle, refresh) or "hey Odysseus, weather".
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root

    property var data: null           // see weather.py for the shape
    property string error: ""
    readonly property bool loading: fetch.running
    property bool open: false
    property bool closing: false      // plays the slide-up, then open = false
    property var screen: null
    property bool autoHide: false     // opened by voice / IPC: goes away by itself

    function show(screen, auto) {
        root.screen = screen ?? Quickshell.screens.find(s => s.name === KWin.activeScreen) ?? Quickshell.screens[0];
        autoHide = auto ?? false;
        closing = false;
        open = true;
        if (!data || Date.now() / 1000 - data.updated > Config.weatherRefreshMinutes * 60) refresh();
    }
    function hide() { if (open) closing = true; }
    function toggle(screen) { open && !closing ? hide() : show(screen, false); }

    function refresh() {
        fetch.command = ["python3", "-I", Quickshell.shellPath("scripts/weather.py"),
                         Config.weatherPlace, Config.weatherFahrenheit ? "fahrenheit" : "celsius", Config.weatherWind];
        fetch.running = true;
    }

    // Keep the bar icon current.
    Timer {
        running: Config.weatherPlace !== "" && Config.weatherInBar
        repeat: true
        triggeredOnStart: true
        interval: Config.weatherRefreshMinutes * 60 * 1000
        onTriggered: root.refresh()
    }
    Process {
        id: fetch
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null;
                try { d = JSON.parse(text); } catch (e) { root.error = "Couldn't read the weather"; return; }
                if (d.error) { root.error = d.error; return; }
                root.error = "";
                root.data = d;
            }
        }
    }

    // Glyphs (Material Design Icons in the Nerd Font) for the icon names weather.py gives.
    function glyph(name, day) {
        const g = cp => String.fromCodePoint(cp);
        switch (name) {
        case "clear":   return day === false ? g(0xF0594) : g(0xF0599);   // night / sunny
        case "partly":  return day === false ? g(0xF0F31) : g(0xF0595);   // night-partly-cloudy / partly-cloudy
        case "cloudy":  return g(0xF0590);
        case "fog":     return g(0xF0591);
        case "drizzle": return g(0xF0F33);   // partly-rainy
        case "rain":    return g(0xF0597);
        case "pour":    return g(0xF0596);
        case "snow":    return g(0xF0598);
        case "sleet":   return g(0xF067F);   // snowy-rainy
        case "storm":   return g(0xF067E);   // lightning-rainy
        }
        return g(0xF0590);
    }
}
