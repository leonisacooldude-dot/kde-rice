// Study mode: bring these apps' windows to the current desktop (scripts/study.py fills in __APPS__).
const apps = __APPS__;
for (const w of workspace.windowList()) {
    const cls = String(w.resourceClass).toLowerCase();
    if (w.normalWindow && apps.some(a => cls.includes(a))) {
        w.desktops = [workspace.currentDesktop];
        workspace.activeWindow = w;
    }
}
