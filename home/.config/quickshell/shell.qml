// Quickshell bar for KDE Plasma (KWin). Tweak things in Config.qml.
// Run: qs        Reloads automatically when you save a file.
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

ShellRoot {
    readonly property bool lockData: LockData.path !== ""   // wakes services/LockData.qml (feeds the lock screen)
    Variants {
        model: Quickshell.screens
        Bar {}
    }
    Variants {   // bloom behind Config.glowApps windows
        model: Quickshell.screens
        Glow {}
    }

    LazyLoader {   // wallpaper transition (grow, dots, slide...), only while switching
        active: Wallpapers.swapStage !== ""
        Variants {
            model: Quickshell.screens
            WallpaperTransition {}
        }
    }

    LazyLoader {   // wallpaper switcher, only exists while open
        active: Wallpapers.pickerOpen
        WallpaperPicker {}
    }

    LazyLoader {   // weather card (weather icon in the bar, or "hey Odysseus, weather")
        active: Weather.open
        WeatherCard {}
    }
    //   qs ipc call weather open   (also: close, toggle, refresh). Not "show": that's a qs command.
    IpcHandler {
        target: "weather"
        function open(): void { Weather.show(null, true); }
        function close(): void { Weather.hide(); }
        function toggle(): void { Weather.toggle(null); }
        function refresh(): void { Weather.refresh(); }
    }

    LazyLoader {   // mini player + lyrics (click the song in the bar)
        active: Player.open
        MediaCard {}
    }
    //   qs ipc call media toggle   (also: open, close)
    IpcHandler {
        target: "media"
        function open(): void { Player.show(null, 0); }
        function close(): void { Player.hide(); }
        function toggle(): void { Player.toggle(null, 0); }
    }

    LazyLoader {   // lights card (right click the bulb in the bar)
        active: Lights.open
        LightsCard {}
    }
    //   qs ipc call lights toggle   (also: card, open, close)
    IpcHandler {
        target: "lights"
        function toggle(): void { Lights.toggleAll(); }
        function card(): void { Lights.toggleCard(null, 0); }
        function open(): void { Lights.show(null, 0); }
        function close(): void { Lights.hide(); }
    }

    LazyLoader {   // quiz card (right click the study timer or the book)
        active: Quiz.open
        QuizCard {}
    }
    //   qs ipc call study toggle   (also: start, stop, pause, skip, quiz)
    IpcHandler {
        target: "study"
        function toggle(): void { Study.toggle(); }
        function start(): void { Study.start(); }
        function stop(): void { Study.stop(); }
        function pause(): void { Study.togglePause(); }
        function skip(): void { Study.skip(); }
        function quiz(): void { Quiz.toggle(null); }
    }

    LazyLoader {   // calendar (click the clock)
        active: Time.calendarOpen
        Calendar {}
    }

    LazyLoader {   // notification centre (bell in the bar)
        active: Notifs.centreOpen
        NotifCentre {}
    }
    LazyLoader {   // reply card for chat notifications
        active: Notifs.replyTo !== null
        ReplyCard {}
    }

    // From a terminal or a KDE shortcut:  qs ipc call wallpaper toggle   (also: next, previous)
    IpcHandler {
        target: "wallpaper"
        function toggle(): void { Wallpapers.toggle(); }
        function next(): void { Wallpapers.next(); }
        function previous(): void { Wallpapers.previous(); }
        function shuffle(): void { Wallpapers.shuffle(); }
        // Transitions: list them, try one by name, or watch them all in turn.
        function transitions(): string { return Wallpapers.swapModes.join(" "); }
        function transition(name: string): string { return Wallpapers.tryTransition(name); }
        function demo(): string { return Wallpapers.demo(); }
    }
    //   qs ipc call clock calendar   (also: format = switch 12/24-hour)
    IpcHandler {
        target: "clock"
        function calendar(): void { Time.toggleCalendar(null, null); }
        function format(): void { Time.toggle24h(); }
    }
    // Hey Odysseus (~/hey-odysseus) reports here: status <listening|ok|fail|idle> <text>
    IpcHandler {
        target: "voice"
        function status(state: string, text: string): void { Voice.show(state, text); }
        function setMuted(on: bool): void { Voice.setMuted(on); }
        function toggleMute(): void { Voice.toggleMute(); }
        function focus(app: string): void { KWin.activateApp(app); }
    }
    //   qs ipc call notifications toggle   (also: dnd, clear, reply)
    IpcHandler {
        target: "notifications"
        function toggle(): void { Notifs.toggleCentre(null); }
        function dnd(): void { Notifs.dnd = !Notifs.dnd; }
        function dndOn(): void { Notifs.dnd = true; }
        function dndOff(): void { Notifs.dnd = false; }
        function clear(): void { Notifs.clearAll(); }
        function reply(): void {   // newest chat notification (bind to a shortcut)
            const n = Notifs.list.find(n => Notifs.isChat(n));
            if (n) Notifs.openReply(n, null);
        }
    }
}
