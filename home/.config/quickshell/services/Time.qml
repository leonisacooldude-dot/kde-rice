// The clock: current time, 12/24-hour choice (right-click the clock; remembered across
// restarts) and the calendar popup (left-click the clock -> Calendar.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs

Singleton {
    id: root
    readonly property date date: clock.date
    readonly property bool use24h: saved.use24h
    readonly property string timeFormat: use24h ? "HH:mm" : "h:mm AP"

    property bool calendarOpen: false
    property var calendarScreen: null
    property real calendarX: 0          // left edge of the clock, in screen pixels

    function toggle24h() {
        saved.use24h = !saved.use24h;
        file.writeAdapter();
    }
    function toggleCalendar(screen, x) {
        if (calendarOpen) { calendarOpen = false; return; }
        calendarScreen = screen ?? Quickshell.screens[0];
        calendarX = x ?? Config.screenMargin;
        calendarOpen = true;
    }

    SystemClock { id: clock; precision: SystemClock.Minutes }

    // ~/.local/state/quickshell/by-shell/<id>/clock.json
    FileView {
        id: file
        path: Quickshell.statePath("clock.json")
        onLoadFailed: err => { if (err === FileViewError.FileNotFound) writeAdapter(); }
        JsonAdapter {
            id: saved
            property bool use24h: Config.clock24h   // first-run default
        }
    }
}
