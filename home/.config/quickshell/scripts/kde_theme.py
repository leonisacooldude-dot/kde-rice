#!/usr/bin/env python3
"""Recolour KDE from the wallpaper palette: title bars, and optionally Dolphin and the panel.

    kde_theme.py '<palette json from palette.py>' [--dolphin=0.8] [--panel]

Title bars: copies your normal colour scheme (or whatever was active before this script
first ran) and changes only [WM] + [Colors:Header] (Breeze/Klassy draw title bars from
Header). Plasma won't re-apply a scheme that's already active, so this alternates between
"WallpaperA" and "WallpaperB" and deletes the old one.

Dolphin (--dolphin=<opacity 0-1>): a full wallpaper-tinted scheme, WallpaperDolphin, set as
Dolphin's own colour scheme (dolphinrc [UiSettings] ColorScheme). Below 1 the Klassy/Breeze
style makes it see-through. KDE caches an app's own scheme once loaded, so new colours show
the next time Dolphin starts (after all its windows are closed).

Panel (--panel): a Plasma Style that borrows all the graphics of your normal one (klassy-dark)
and only swaps in wallpaper colours. Alternates "Wallpaper A"/"Wallpaper B" the same way.

Undo: plasma-apply-colorscheme BreezeDark; plasma-apply-desktoptheme klassy-dark; in Dolphin:
menu > Settings > Window Colour Scheme > KvCyan. Turn off the switches in Config.qml first,
or it all comes back on the next wallpaper change.
"""
import colorsys, configparser, io, json, os, shutil, subprocess, sys

BASE = "BreezeDark"            # colour scheme to copy if the current one can't be worked out
BASE_STYLE = "klassy-dark"     # Plasma Style to borrow from if the current one can't be worked out
SCHEMES = os.path.expanduser("~/.local/share/color-schemes")
STYLES = os.path.expanduser("~/.local/share/plasma/desktoptheme")
STATE = os.path.expanduser("~/.local/state/qsbar")
SEARCH = [SCHEMES, "/usr/share/color-schemes"]
STYLE_SEARCH = [STYLES, "/usr/share/plasma/desktoptheme"]
NAMES = ("WallpaperA", "WallpaperB")              # global colour schemes
STYLE_IDS = ("wallpaper-a", "wallpaper-b")        # Plasma Styles
DOLPHIN = "WallpaperDolphin"
HEADER = "# Generated from the wallpaper by ~/.config/quickshell/scripts/kde_theme.py\n" \
         "# {what}. Rewritten on every wallpaper change, don't edit.\n\n"


# ── Colour helpers ──
def rgb(hexc):
    h = hexc.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def make(h, l, s, a=None):
    """HLS (0-1) -> 'r,g,b' or 'r,g,b,a', the format KDE colour schemes use."""
    r, g, b = colorsys.hls_to_rgb(h % 1, max(0, min(1, l)), max(0, min(1, s)))
    out = f"{round(r * 255)},{round(g * 255)},{round(b * 255)}"
    return out if a is None or a >= 1 else f"{out},{round(a * 255)}"


# ── Files ──
def read_ini(path):
    c = configparser.ConfigParser(interpolation=None, strict=False)
    c.optionxform = str   # keep key case
    c.read(path)
    return c


def render(c, what):
    buf = io.StringIO()
    buf.write(HEADER.format(what=what))
    c.write(buf, space_around_delimiters=False)
    return buf.getvalue()


def write_if_changed(path, text):
    try:
        if open(path).read() == text:
            return False
    except OSError:
        pass
    with open(path + ".tmp", "w") as f:
        f.write(text)
    os.replace(path + ".tmp", path)
    return True


def first_existing(*paths):
    return next((p for p in paths if p and os.path.exists(p)), None)


def remember(key, current, ours, default):
    """The user's own scheme/style: saved the first time we see one that isn't ours."""
    path = os.path.join(STATE, key)
    if current and current not in ours:
        with open(path, "w") as f:
            f.write(current + "\n")
    try:
        return open(path).read().strip() or default
    except OSError:
        return default


def current_from(cmd):
    out = subprocess.run(cmd, capture_output=True, text=True).stdout
    for line in out.splitlines():
        if "(current" in line:
            return line.strip().lstrip("* ").split(" ")[0]
    return None


class Palette:
    """Every colour we hand out, worked out once from the wallpaper."""

    def __init__(self, pal):
        avg = [sum(rgb(c)[i] for c in pal["strips"]) / len(pal["strips"]) for i in range(3)]
        h, _, s = colorsys.rgb_to_hls(*avg)
        ah, al, asat = colorsys.rgb_to_hls(*rgb(pal["accent"]))
        self.h, self.s = h, s
        self.tint = min(s * 1.2, 0.45)                 # how coloured the dark backgrounds are
        self.fg, self.fg_dim = make(h, 0.90, 0.30), make(h, 0.60, 0.15)
        self.acc = make(ah, max(al, 0.65), max(asat, 0.55))           # links, focus, hover
        self.sel = make(ah, 0.42, max(0.45, min(asat, 0.75)))         # selected things
        self.sel_alt = make(ah, 0.34, 0.5)
        self.sel_fg, self.sel_fg_dim = make(ah, 0.97, 0.25), make(ah, 0.85, 0.2)
        # Title bar: dark, tinted; inactive a step darker and dimmer.
        self.act = (make(h, 0.13, self.tint), make(h, 0.11, self.tint), self.fg)
        self.ina = (make(h, 0.10, min(s, 0.30)), make(h, 0.085, min(s, 0.30)), make(h, 0.55, 0.12))
        self.wm = {"activeBackground": self.act[0], "activeBlend": self.act[2], "activeForeground": self.act[2],
                   "inactiveBackground": self.ina[0], "inactiveBlend": self.ina[2], "inactiveForeground": self.ina[2]}

    def bg(self, l, a=None):
        return make(self.h, l, self.tint, a)

    def set_header(self, c, alpha=None):
        for sec, (bg, alt, fg) in (("Colors:Header", self.act), ("Colors:Header][Inactive", self.ina)):
            if sec not in c:
                c[sec] = dict(c["Colors:Window"]) if "Colors:Window" in c else {}
            if alpha is not None and alpha < 1:   # same see-through-ness as the rest of the window
                bg, alt = f"{bg},{round(alpha * 255)}", f"{alt},{round(alpha * 255)}"
            c[sec].update({"BackgroundNormal": bg, "BackgroundAlternate": alt, "ForegroundNormal": fg})

    def tint_all(self, c, alpha=None):
        """Tint every colour set of a scheme (for Dolphin and the panel)."""
        a = alpha if alpha is not None and alpha < 1 else None
        for sec, bg, alt in (("Colors:Window", self.bg(0.10, a), self.bg(0.12, a)),
                             ("Colors:View", self.bg(0.075, a), self.bg(0.095, a)),
                             ("Colors:Button", self.bg(0.16), self.bg(0.19)),
                             ("Colors:Tooltip", self.bg(0.09), self.bg(0.11)),
                             ("Colors:Complementary", self.bg(0.08), self.bg(0.10))):
            if sec not in c:
                c[sec] = dict(c["Colors:Window"])
            c[sec].update({"BackgroundNormal": bg, "BackgroundAlternate": alt,
                           "ForegroundNormal": self.fg, "ForegroundInactive": self.fg_dim,
                           "ForegroundActive": self.acc, "ForegroundLink": self.acc,
                           "DecorationFocus": self.acc, "DecorationHover": self.acc})
        c["Colors:Selection"].update({"BackgroundNormal": self.sel, "BackgroundAlternate": self.sel_alt,
                                      "ForegroundNormal": self.sel_fg, "ForegroundInactive": self.sel_fg_dim,
                                      "ForegroundActive": self.sel_fg,
                                      "DecorationFocus": self.acc, "DecorationHover": self.acc})
        c["WM"] = self.wm
        self.set_header(c, alpha)


# ── The three jobs ──
def do_dolphin(p, src, base, opacity):
    d = read_ini(src)
    p.tint_all(d, opacity)
    d["General"]["Name"] = DOLPHIN
    d["General"]["ColorScheme"] = DOLPHIN
    write_if_changed(os.path.join(SCHEMES, DOLPHIN + ".colors"), render(d, f"Dolphin's colour scheme (copy of {base})"))

    # Point Dolphin at it (once), remembering what it used before.
    rc = ["--file", "dolphinrc", "--group", "UiSettings", "--key", "ColorScheme"]
    before = subprocess.run(["kreadconfig6", *rc], capture_output=True, text=True).stdout.strip()
    if before != DOLPHIN:
        with open(os.path.join(STATE, "dolphin-scheme-before"), "w") as f:
            f.write(before + "\n")
        subprocess.run(["kwriteconfig6", *rc, DOLPHIN])


def do_panel(p, scheme_src):
    cur = current_from(["plasma-apply-desktoptheme", "--list-themes"])
    base = remember("panel-base", cur, STYLE_IDS, BASE_STYLE)
    base_dir = first_existing(*(os.path.join(d, base) for d in STYLE_SEARCH))
    if not base_dir:
        return

    # Colours: the base style's own colors file if it has one, else the colour scheme.
    c = read_ini(first_existing(os.path.join(base_dir, "colors"), scheme_src))
    p.tint_all(c)
    c["General"]["Name"] = "Wallpaper"
    colors = render(c, f"Plasma Style colours (copy of {base})")

    # Already showing exactly these colours? Then leave it alone.
    if cur in STYLE_IDS:
        try:
            if open(os.path.join(STYLES, cur, "colors")).read() == colors:
                return
        except OSError:
            pass

    new = STYLE_IDS[1] if cur == STYLE_IDS[0] else STYLE_IDS[0]
    old = STYLE_IDS[0] if new == STYLE_IDS[1] else STYLE_IDS[1]
    out = os.path.join(STYLES, new)
    os.makedirs(out, exist_ok=True)

    # metadata.json: the base's, renamed.
    try:
        meta = json.load(open(os.path.join(base_dir, "metadata.json")))
    except (OSError, ValueError):
        meta = {"KPlugin": {}, "X-Plasma-API": "5.0"}
    kp = meta.setdefault("KPlugin", {})
    for k in [k for k in kp if k.startswith(("Name[", "Description["))]:
        del kp[k]
    kp.update({"Id": new, "Name": "Wallpaper " + new[-1].upper(),
               "Description": f"{base} with colours from the wallpaper (generated by the Quickshell bar)"})
    write_if_changed(os.path.join(out, "metadata.json"), json.dumps(meta, indent=4) + "\n")

    # plasmarc: the base's settings, falling back to the base for every graphic.
    rc = read_ini(os.path.join(base_dir, "plasmarc"))
    if "Settings" not in rc:
        rc["Settings"] = {}
    rc["Settings"]["FallbackTheme"] = base
    write_if_changed(os.path.join(out, "plasmarc"), render(rc, f"Plasma Style settings (copy of {base})"))
    write_if_changed(os.path.join(out, "colors"), colors)

    if subprocess.run(["plasma-apply-desktoptheme", new], capture_output=True).returncode == 0:
        shutil.rmtree(os.path.join(STYLES, old), ignore_errors=True)


def do_titlebars(p, g, base, cur):
    # Nothing to do if the title bar already has these colours (e.g. the bar restarted).
    kg = read_ini(os.path.expanduser("~/.config/kdeglobals"))
    if cur in NAMES and kg.get("WM", "activeBackground", fallback="") == p.act[0] \
            and kg.get("WM", "inactiveBackground", fallback="") == p.ina[0]:
        return
    new = NAMES[1] if cur == NAMES[0] else NAMES[0]
    old = NAMES[0] if new == NAMES[1] else NAMES[1]
    g["WM"] = p.wm
    p.set_header(g)
    g["General"]["Name"] = new
    g["General"]["ColorScheme"] = new
    write_if_changed(os.path.join(SCHEMES, new + ".colors"),
                     render(g, f"Copy of {base} with title-bar colours changed"))
    if subprocess.run(["plasma-apply-colorscheme", new], capture_output=True).returncode == 0:
        try:
            os.remove(os.path.join(SCHEMES, old + ".colors"))
        except OSError:
            pass


def main():
    p = Palette(json.loads(sys.argv[1]))
    dolphin, panel = None, False
    for arg in sys.argv[2:]:
        if arg.startswith("--dolphin="):
            dolphin = max(0.3, min(1.0, float(arg.split("=", 1)[1])))
        elif arg == "--panel":
            panel = True

    os.makedirs(STATE, exist_ok=True)
    os.makedirs(SCHEMES, exist_ok=True)
    cur = current_from(["plasma-apply-colorscheme", "-l"])
    base = remember("titlebar-base", cur, NAMES, BASE)
    src = first_existing(*(os.path.join(d, base + ".colors") for d in SEARCH),
                         *(os.path.join(d, BASE + ".colors") for d in SEARCH))
    if not src:
        sys.exit(f"kde_theme: can't find {base}.colors")

    if dolphin is not None:
        do_dolphin(p, src, base, dolphin)
    if panel:
        do_panel(p, src)
    do_titlebars(p, read_ini(src), base, cur)


if __name__ == "__main__":
    main()
