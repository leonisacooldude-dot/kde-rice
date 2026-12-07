// Notifications: the bar is the notification server (replaces Plasma's popups).
// New ones show as a pill in the middle of the bar (Bar.qml -> NotifPill); all of them are
// kept in the centre (NotifCentre.qml, opened by the bell). Clicking a chat app's
// notification (Config.notifReplyApps) opens the reply card (ReplyCard.qml).
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import qs

Singleton {
    id: root

    // Newest first.
    readonly property var list: server.trackedNotifications.values.slice().reverse()
    readonly property int count: list.length
    property bool dnd: false            // Do not disturb: no pill (critical ones still show)

    property var popup: null            // the one in the bar right now
    property bool centreOpen: false
    property var centreScreen: null
    property var replyTo: null          // the reply card is open for this one
    property var replyScreen: null

    // Arrival times, by notification id (notifications don't carry one).
    property var times: ({})
    property real now: Date.now()
    Timer { interval: 30000; running: root.count > 0; repeat: true; onTriggered: root.now = Date.now() }

    function ago(n) {
        const t = times[n?.id];
        if (!t) return "";
        const m = Math.floor((now - t) / 60000);
        return m < 1 ? "now" : m < 60 ? m + " min" : Math.floor(m / 60) + " h";
    }
    function appLabel(n) {
        const a = n?.appName || "Other";
        return a.charAt(0).toUpperCase() + a.slice(1);
    }
    function screenFor(screen) {
        return screen ?? Quickshell.screens.find(s => s.name === KWin.activeScreen) ?? Quickshell.screens[0];
    }
    // Which Config.notifReplyApps entry this notification is from ("" = none).
    function chatApp(n) {
        const who = ((n?.appName ?? "") + " " + (n?.desktopEntry ?? "")).toLowerCase();
        return Config.notifReplyApps.find(a => who.includes(a)) ?? "";
    }
    function isChat(n) { return chatApp(n) !== ""; }
    // The app's own icon (Discord sends only a desktop entry, no icon name).
    function appIconFor(n) {
        if (!n) return "";
        for (const name of [n.appIcon, n.desktopEntry, (n.appName ?? "").toLowerCase()]) {
            if (!name) continue;
            if (name.startsWith("/") || name.startsWith("file:") || name.startsWith("image:")) return name;
            const p = Quickshell.iconPath(name, true);
            if (p) return p;
        }
        return "";
    }
    // Sender picture if there is one, else the app icon.
    function icon(n) {
        if (!n) return "";
        return n.image || appIconFor(n);
    }

    // Click on a notification: chat apps get the reply card, everything else opens its app.
    function activate(n, screen) {
        if (!n) return;
        if (isChat(n)) { openReply(n, screen); return; }
        invokeDefault(n);
        if (n.tracked) n.dismiss();
        if (popup === n) popup = null;
        centreOpen = false;
    }
    function invokeDefault(n) {
        const a = n.actions.find(a => a.identifier === "default") ?? n.actions[0];
        if (a) a.invoke();
    }
    function dismiss(n) {
        if (popup === n) popup = null;
        if (replyTo === n) replyTo = null;
        if (n?.tracked) n.dismiss();
    }
    function clearAll() {
        for (const n of list.slice()) n.dismiss();
        popup = null;
    }

    // Mouse over the pill keeps it in the bar.
    function hold(on) { if (on) popupTimer.stop(); else if (popup) popupTimer.restart(); }

    function toggleCentre(screen) {
        if (centreOpen) { centreOpen = false; return; }
        centreScreen = screenFor(screen);
        replyTo = null;
        centreOpen = true;
    }
    function openReply(n, screen) {
        replyScreen = screenFor(screen);
        centreOpen = false;
        popup = null;
        replyTo = n;
    }
    function closeReply() { replyTo = null; }

    // Send a reply. Apps that support inline replies get it directly. Discord doesn't, so:
    // copy the text, open the message in Discord (its own click action), bring Discord to the
    // front, and once KWin says it's focused, paste (scripts/paste.py). Enter only with
    // Config.notifReplyAutoSend, so a slow channel switch can't send it to the wrong chat.
    property string pasteInto: ""
    property int pasteTries: 0
    function reply(n, text) {
        if (!n || text.trim() === "") return;
        if (n.hasInlineReply) {
            n.sendInlineReply(text);
            dismiss(n);
            return;
        }
        const app = chatApp(n) || (n.appName ?? "").toLowerCase();
        Quickshell.execDetached(["wl-copy", "--", text]);
        invokeDefault(n);
        dismiss(n);
        KWin.activateApp(app);
        pasteInto = app;
        pasteTries = 0;
        pasteCheck.restart();
    }
    Timer {
        id: pasteCheck
        interval: 150
        repeat: true
        onTriggered: {
            if (KWin.appClass.toLowerCase().includes(root.pasteInto)) {
                stop();
                const cmd = ["python3", "-I", Quickshell.shellPath("scripts/paste.py")];
                if (Config.notifReplyAutoSend) cmd.push("--enter");
                Quickshell.execDetached(cmd);
            } else if (++root.pasteTries > 20) {   // 3 s and it never came forward
                stop();
                Quickshell.execDetached(["notify-send", "-a", "Quickshell bar", "Reply copied",
                                         "Couldn't bring " + root.pasteInto + " forward. Paste it there with Ctrl+V."]);
            }
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        actionIconsSupported: false
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        imageSupported: true
        inlineReplySupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const t = Object.assign({}, root.times);
            t[n.id] = Date.now();
            root.times = t;
            root.now = Date.now();
            if (!root.dnd || n.urgency === NotificationUrgency.Critical) {
                root.popup = n;
                popupTimer.restart();
            }
            // Keep the history to Config.notifMax (oldest go first).
            const all = server.trackedNotifications.values;
            for (let i = 0; i < all.length - Config.notifMax; i++) all[i].dismiss();
        }
    }

    Timer {
        id: popupTimer
        interval: Config.notifPopupSeconds * 1000
        onTriggered: {
            const n = root.popup;
            root.popup = null;
            if (n && n.transient && n.tracked) n.expire();   // "don't keep me" notifications
        }
    }
}
