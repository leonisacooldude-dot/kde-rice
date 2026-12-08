#!/usr/bin/env python3
"""spotify-theme.py '<lockdata json>' | --from-cache: colour Spotify (Spicetify theme "Wallpaper") like the bar.

Writes the theme's color.ini (so `spicetify apply` keeps the colours) and, when Spicetify is applied
with the Wallpaper theme, Spotify's own colors.css. The theme's theme.js notices the new colors.css
within a few seconds and fades to it, no restart needed.
Called by services/LockData.qml whenever the wallpaper or its colours change.
QSBAR_SPOTIFY_XPUI=<dir> writes colors.css there instead (for testing).
"""
import configparser
import json
import os
import re
import sys
from pathlib import Path

SPICE = Path(os.environ.get("SPICETIFY_CONFIG") or Path.home() / ".config/spicetify")
THEME = SPICE / "Themes/Wallpaper"


def rgb(c):
    """QML colour (#rrggbb or #aarrggbb) -> (r, g, b), alpha dropped."""
    c = c.lstrip("#")[-6:]
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    """t of the way from colour a to colour b."""
    return tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def hexs(c):
    return "%02x%02x%02x" % c


def colours(d):
    """The bar's colours -> Spicetify's colour names. Everything is built on the bar's panel colour."""
    text, dim = rgb(d.get("text", "#eeeeee")), rgb(d.get("textDim", "#aaaaaa"))
    accent, accent_alt = rgb(d.get("accent", "#88aaff")), rgb(d.get("accentAlt", d.get("accent", "#88aaff")))
    base = rgb(d.get("panelBg", "#151515"))
    return {
        "text": text,
        "subtext": dim,
        "sidebar": base,                      # the background behind the panels
        "main": mix(base, text, 0.045),       # the panels
        "main-elevated": mix(base, text, 0.09),
        "card": mix(base, text, 0.09),        # menus, tooltips
        "highlight": mix(base, text, 0.13),   # hovered rows
        "highlight-elevated": mix(base, text, 0.17),
        "tab-active": mix(base, text, 0.13),
        "player": mix(base, accent, 0.28),
        "selected-row": text,
        "button": accent,
        "button-active": accent_alt,
        "button-disabled": dim,
        "accent-text": rgb(d.get("accentText", "#111111")),   # text on accent buttons (theme's own)
        "border": mix(base, text, 0.13),      # panel outlines, like the bar's pills (theme's own)
        "notification": mix(base, accent, 0.55),
        "notification-error": (229, 83, 75),
        "misc": dim,
        "shadow": (0, 0, 0),
    }


def color_ini(c):
    w = max(map(len, c))
    return "; Written by ~/.config/quickshell/scripts/spotify-theme.py from the bar's colours.\n[wallpaper]\n" + \
        "".join(f"{k:<{w}} = {hexs(v)}\n" for k, v in c.items())


def colors_css(c, font):
    """The same file `spicetify apply` makes from color.ini, plus the bar's font."""
    return ":root {\n" + "".join(f"    --spice-{k}: #{hexs(v)};\n" for k, v in c.items()) + "\n" + \
        "".join(f"    --spice-rgb-{k}: {','.join(map(str, v))};\n" for k, v in c.items()) + \
        f'\n    --qsbar-font: "{font}";\n}}\n'


def write(path, text):
    """Write only when it changed (theme.js reloads on any change)."""
    if path.exists() and path.read_text() == text:
        return
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text)
    tmp.replace(path)


def xpui():
    """Spotify's xpui folder, if Spicetify is applied there with this theme."""
    if os.environ.get("QSBAR_SPOTIFY_XPUI"):
        return Path(os.environ["QSBAR_SPOTIFY_XPUI"])
    cfg = configparser.ConfigParser(inline_comment_prefixes=(";",), strict=False)
    try:
        cfg.read(SPICE / "config-xpui.ini")
        s = cfg["Setting"]
        if s.get("current_theme") != "Wallpaper" or s.get("color_scheme", "wallpaper") != "wallpaper":
            return None
        p = Path(s.get("spotify_path", "")) / "Apps/xpui"
    except (KeyError, configparser.Error):
        return None
    return p if (p / "index.html").exists() else None


def main():
    if not THEME.is_dir():
        return                                    # theme not installed: nothing to do
    if sys.argv[1:] == ["--from-cache"]:          # what the lock screen has now
        cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "qsbar/lockdata.qml"
        d = json.loads(re.search(r"d: \((\{.*\})\) \}", cache.read_text(), re.S).group(1))
    else:
        d = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {}
    c = colours(d)
    write(THEME / "color.ini", color_ini(c))
    out = xpui()
    if out:
        write(out / "colors.css", colors_css(c, d.get("font", "JetBrainsMono Nerd Font")))


if __name__ == "__main__":
    main()
