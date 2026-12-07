// One-shot KWin script (loaded by services/KWin.qml activateApp): bring the first normal
// window whose class contains __CLASS__ to the front, unminimising it if needed.
const want = __CLASS__;
for (const w of workspace.windowList()) {
    if (w.normalWindow && String(w.resourceClass).toLowerCase().includes(want)) {
        if (w.minimized) w.minimized = false;
        workspace.activeWindow = w;
        break;
    }
}
