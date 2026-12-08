#!/usr/bin/env python3
"""greeter.py '<lockdata json>' | --from-cache: make the login screen (greetd + ReGreet) look like the desktop.

Writes background.jpg (the wallpaper, blurred) and regreet.css (the bar's colours) into
/var/lib/qsbar-greeter, which /etc/greetd/regreet.toml and /etc/greetd/regreet.css point at.
Called by services/LockData.qml whenever the wallpaper or its colours change. Does nothing until
that folder exists (one-time: sudo bash ~/.config/quickshell/greeter/install.sh).
QSBAR_GREETER_DIR=<dir> writes somewhere else (for testing).
"""
import hashlib
import json
import os
import sys
import urllib.parse
from pathlib import Path

OUT = Path(os.environ.get("QSBAR_GREETER_DIR", "/var/lib/qsbar-greeter"))
W, H = 2560, 1440


def rgba(c, alpha=None):
    """QML colour (#rrggbb or #aarrggbb) -> CSS rgba(), optionally with a new alpha."""
    c = c.lstrip("#")
    a = 1.0
    if len(c) == 8:
        a, c = int(c[:2], 16) / 255, c[2:]
    r, g, b = (int(c[i:i + 2], 16) for i in (0, 2, 4))
    return f"rgba({r}, {g}, {b}, {a if alpha is None else alpha:.3f})"


def background(d):
    src = d.get("still") or d.get("source") or ""
    if src.startswith("file://"):
        src = urllib.parse.unquote(src[7:])
    if not src or not Path(src).is_file():
        return
    key = hashlib.sha1(f"{src}:{Path(src).stat().st_mtime}".encode()).hexdigest()
    stamp = OUT / "background.key"
    if stamp.exists() and stamp.read_text() == key and (OUT / "background.jpg").exists():
        return
    from PIL import Image, ImageEnhance, ImageFilter
    im = Image.open(src).convert("RGB")
    scale = max(W / im.width, H / im.height)       # cover the screen
    im = im.resize((round(im.width * scale), round(im.height * scale)), Image.LANCZOS)
    x, y = (im.width - W) // 2, (im.height - H) // 2
    im = im.crop((x, y, x + W, y + H))
    im = im.filter(ImageFilter.GaussianBlur(28))
    im = ImageEnhance.Brightness(im).enhance(0.72)
    tmp = OUT / "background.jpg.tmp"
    im.save(tmp, "JPEG", quality=90)
    os.chmod(tmp, 0o644)
    tmp.replace(OUT / "background.jpg")
    stamp.write_text(key)


CSS = """/* Written by ~/.config/quickshell/scripts/greeter.py: the bar's colours, for the login screen. */
* {{ font-family: "{font}"; }}
window {{ background: #0b0b0c; }}
label {{ color: {text}; }}

/* the login card */
overlay > frame:nth-child(2) {{
    background: {panel};
    border: 1px solid {border};
    border-radius: 24px;
    box-shadow: 0 18px 60px rgba(0, 0, 0, 0.5);
    padding: 14px 18px 10px 18px;
}}
overlay > frame:nth-child(2) grid > label {{ color: {dim}; font-size: 14px; }}
overlay > frame:nth-child(2) grid > label:first-child {{ color: {text}; font-size: 22px; margin-bottom: 4px; }}

/* the clock, big, over the wallpaper (ReGreet 0.5: the 3rd thing on screen) */
overlay > frame:nth-child(3) {{
    background: transparent;
    border: none;
    box-shadow: none;
    margin-top: 130px;
}}
overlay > frame:nth-child(3) label {{
    color: {text};
    font-size: 84px;
    font-weight: 800;
    text-shadow: 0 4px 24px rgba(0, 0, 0, 0.55);
}}

/* text boxes and drop-downs */
entry, combobox button.combo {{
    background: {field};
    color: {text};
    border: 1px solid {border};
    border-radius: 12px;
    box-shadow: none;
    outline: none;
    min-height: 40px;
    padding: 0 12px;
}}
entry:focus-within, combobox button.combo:focus {{ border-color: {accent}; box-shadow: 0 0 0 2px {accent_soft}; }}
entry text selection {{ background: {accent_soft}; }}
entry image {{ color: {dim}; }}
combobox arrow {{ color: {dim}; }}

/* buttons */
button {{
    background: {field};
    color: {text};
    border: 1px solid {border};
    border-radius: 12px;
    box-shadow: none;
    outline: none;
    min-height: 34px;
    padding: 0 14px;
}}
button:hover {{ background: {field_hover}; }}
button:checked {{ background: {accent_soft}; border-color: {accent}; }}
button.suggested-action {{
    background: {accent};
    color: {accent_text};
    border: none;
    font-weight: bold;
    padding: 0 26px;
}}
button.suggested-action:hover {{ background: {accent_alt}; }}
button.suggested-action label, button.destructive-action label {{ color: inherit; }}

/* Reboot / Power Off: pills like the bar's */
button.destructive-action {{
    background: {panel};
    color: {dim};
    border: 1px solid {border};
    border-radius: 999px;
    padding: 0 20px;
}}
button.destructive-action:hover {{ background: {accent_alt}; color: {accent_text}; border-color: {accent_alt}; }}

/* messages ("Wrong password" etc.) */
infobar, infobar > revealer > box {{ background: {panel}; border-radius: 14px; border: none; }}
infobar label {{ color: {text}; }}

popover contents, popover arrow {{ background: {panel_solid}; border: 1px solid {border}; border-radius: 12px; }}
popover modelbutton:hover, popover row:hover {{ background: {field_hover}; }}
tooltip {{ background: {panel_solid}; border-radius: 8px; }}
"""


def css(d):
    text = d.get("text", "#eeeeee")
    return CSS.format(
        font=d.get("font", "JetBrainsMono Nerd Font"),
        text=rgba(text), dim=rgba(d.get("textDim", "#aaaaaa")),
        accent=rgba(d.get("accent", "#88aaff")), accent_alt=rgba(d.get("accentAlt", d.get("accent", "#88aaff"))),
        accent_soft=rgba(d.get("accent", "#88aaff"), 0.35), accent_text=rgba(d.get("accentText", "#111111")),
        panel=rgba(d.get("panelBg", "#e0151515")), panel_solid=rgba(d.get("panelBg", "#151515"), 0.97),
        border=rgba(d.get("pillBorder", "#40ffffff")),
        field=rgba(text, 0.07), field_hover=rgba(text, 0.14),
    )


def main():
    if not OUT.is_dir() or not os.access(OUT, os.W_OK):
        return                                   # not installed: nothing to do
    if sys.argv[1:] == ["--from-cache"]:          # what the lock screen has now (install.sh uses this)
        import re
        cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "qsbar/lockdata.qml"
        d = json.loads(re.search(r"d: \((\{.*\})\) \}", cache.read_text(), re.S).group(1))
    else:
        d = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {}
    try:
        background(d)
    except Exception as e:                       # a bad image shouldn't stop the colours
        print("greeter.py: background:", e, file=sys.stderr)
    tmp = OUT / "regreet.css.tmp"
    tmp.write_text(css(d))
    os.chmod(tmp, 0o644)
    tmp.replace(OUT / "regreet.css")


if __name__ == "__main__":
    main()
