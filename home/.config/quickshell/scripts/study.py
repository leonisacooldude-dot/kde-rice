#!/usr/bin/env python3
"""Study mode's desktop side (services/Study.qml runs it; settings come from Config.qml as JSON).

    study.py start  SETTINGS   Study desktop, Obsidian, lights "focus", the playlist, your links
    study.py phase  focus|break SETTINGS   lights for the focus block / the break
    study.py stop   SETTINGS   everything back, and a line in today's Study log note

Notifications (do not disturb) are handled by the bar itself.
"""
import datetime
import json
import os
import subprocess
import sys
import time
import urllib.parse
from pathlib import Path

HERE = Path(__file__).resolve().parent
RUN = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "qsbar-study.json"
LIGHTS = Path.home() / "hey-odysseus/lights"
SPOTIFY = Path.home() / "hey-odysseus/spotify-play"
VDM = ["org.kde.KWin", "/VirtualDesktopManager", "org.kde.KWin.VirtualDesktopManager"]


def busctl(*args, json_out=False):
    cmd = ["busctl", "--user"] + (["--json=short"] if json_out else []) + list(args)
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    return json.loads(out)["data"] if json_out and out.strip() else out


def desktops():
    return busctl("get-property", *VDM, "desktops", json_out=True)   # [[position, id, name], ...]


def current():
    return busctl("get-property", *VDM, "current", json_out=True)


def switch(desk_id):
    busctl("set-property", *VDM, "current", "s", desk_id)


def move_apps(apps):
    """Run kwin/study-move.js once: those apps' windows come to the current desktop."""
    src = (HERE.parent / "kwin/study-move.js").read_text().replace("__APPS__", json.dumps(apps))
    out = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp")) / "qsbar-study-move.js"
    out.write_text(src)
    s = ["org.kde.KWin", "/Scripting", "org.kde.kwin.Scripting"]
    busctl("call", *s, "unloadScript", "s", "qsbar-study-move")
    busctl("call", *s, "loadScript", "ss", str(out), "qsbar-study-move")
    busctl("call", *s, "start")


def bg(cmd):
    """Fire and forget (lights and Spotify take a couple of seconds)."""
    if Path(cmd[0]).exists():
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)


def start(cfg):
    state = {"previous": current(), "created": ""}
    if cfg.get("ownDesktop"):
        names = {d[2]: d[1] for d in desktops()}
        if "Study" not in names:
            busctl("call", *VDM, "createDesktop", "us", str(len(names)), "Study")
            time.sleep(0.3)
            names = {d[2]: d[1] for d in desktops()}
            state["created"] = names.get("Study", "")
        if names.get("Study"):
            switch(names["Study"])
            time.sleep(0.3)
            move_apps(["obsidian"])              # already open somewhere else: bring it here first
    RUN.write_text(json.dumps(state))

    if cfg.get("vaultName"):
        subprocess.Popen(["xdg-open", "obsidian://open?vault=" + urllib.parse.quote(cfg["vaultName"])],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    for link in cfg.get("open", []):
        subprocess.Popen(["xdg-open", os.path.expanduser(link)], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    if cfg.get("lights"):
        bg(["sh", "-c", f'"{LIGHTS}" save study; "{LIGHTS}" scene "{cfg.get("focusScene", "focus")}"'])
    if cfg.get("playlist"):
        bg([str(SPOTIFY), "mine", cfg["playlist"]])
    if cfg.get("ownDesktop"):
        time.sleep(5)                            # Obsidian just started: make sure it landed here
        move_apps(["obsidian"])


def phase(which, cfg):
    if cfg.get("lights"):
        bg([str(LIGHTS), "scene", cfg.get("focusScene" if which == "focus" else "breakScene", "relax")])


def stop(cfg):
    try:
        state = json.loads(RUN.read_text())
    except (FileNotFoundError, ValueError):
        state = {}
    RUN.unlink(missing_ok=True)
    if cfg.get("lights"):
        bg([str(LIGHTS), "restore", "study"])
    ids = {d[1] for d in desktops()}
    if state.get("previous") in ids:
        switch(state["previous"])
    if state.get("created") in ids:
        busctl("call", *VDM, "removeDesktop", "s", state["created"])   # its windows move to a neighbour
    log(cfg)


def log(cfg):
    """One line in today's Study log note: when, how many focus blocks, how long."""
    vault = Path(os.path.expanduser(cfg.get("vault", "")))
    minutes, blocks, began = int(cfg.get("minutes", 0)), int(cfg.get("blocks", 0)), cfg.get("began", "")
    if not vault.is_dir() or minutes < 1:
        return
    today = datetime.date.today().isoformat()
    note = vault / "Study log" / f"{today}.md"
    if not note.exists():
        tpl = vault / "Templates" / "Study session.md"
        note.parent.mkdir(exist_ok=True)
        note.write_text(tpl.read_text().replace("{{date}}", today) if tpl.exists() else f"# Study session — {today}\n")
    text = note.read_text()
    if "## Study mode" not in text:
        text = text.rstrip("\n") + "\n\n## Study mode\n"
    end = datetime.datetime.now().strftime("%H:%M")
    text = text.rstrip("\n") + f"\n- {began}–{end} · {blocks} focus block{'s' if blocks != 1 else ''} · {minutes} min\n"
    note.write_text(text)


if __name__ == "__main__":
    cmd = sys.argv[1]
    if cmd == "phase":
        phase(sys.argv[2], json.loads(sys.argv[3]))
    else:
        {"start": start, "stop": stop}[cmd](json.loads(sys.argv[2]))
