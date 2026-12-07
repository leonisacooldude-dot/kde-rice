#!/usr/bin/env python3
"""Write a kitty colour theme from the wallpaper palette and reload open kitty windows.

    kitty_theme.py '<palette json from palette.py>'

Writes ~/.config/kitty/wallpaper-theme.conf (kitty.conf includes it after campfire.conf),
then sends SIGUSR1 to kitty processes, which makes them reload their config live.
ANSI colours keep their meaning (red stays red) but lean towards the wallpaper's hues.
"""
import colorsys, json, os, signal, sys

OUT = os.path.expanduser("~/.config/kitty/wallpaper-theme.conf")


def rgb(hexc):
    h = hexc.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def hls(hexc):
    return colorsys.rgb_to_hls(*rgb(hexc))   # (h, l, s), each 0..1


def make(h, l, s):
    r, g, b = colorsys.hls_to_rgb(h % 1, max(0, min(1, l)), max(0, min(1, s)))
    return "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def hue_dist(a, b):
    d = abs(a - b) % 1
    return min(d, 1 - d)


def main():
    pal = json.loads(sys.argv[1])
    colours = pal["strips"] + [pal["accent"], pal["accent2"]]
    vivid = [hls(c) for c in colours if hls(c)[2] > 0.25 and 0.15 < hls(c)[1] < 0.9]

    # Average colour -> background / foreground tint.
    avg = [sum(rgb(c)[i] for c in pal["strips"]) / len(pal["strips"]) for i in range(3)]
    ah, al, as_ = colorsys.rgb_to_hls(*avg)
    acc_h, acc_l, acc_s = hls(pal["accent"])

    def ansi(base_hue, l, s):
        """Standard ANSI hue, pulled up to 40% of the way to the nearest wallpaper hue."""
        h = base_hue / 360
        if vivid:
            near = min(vivid, key=lambda c: hue_dist(c[0], h))
            d = near[0] - h
            d = (d + 0.5) % 1 - 0.5            # shortest way round
            if abs(d) < 0.12:
                h += d * 0.4
        return make(h, l, s)

    sat = max(0.4, min(0.7, as_ + 0.25))
    hues = {"1": 5, "2": 100, "3": 45, "4": 210, "5": 320, "6": 170}   # red green yellow blue magenta cyan
    lines = [
        "# Generated from the wallpaper by ~/.config/quickshell/scripts/kitty_theme.py. Don't edit:",
        "# it is rewritten on every wallpaper change. (Turn off: kittyFollowsWallpaper in Config.qml)",
        f"background            {make(ah, 0.06, min(as_, 0.45))}",
        f"foreground            {make(ah, 0.90, 0.30)}",
        f"cursor                {make(acc_h, max(acc_l, 0.65), max(acc_s, 0.5))}",
        f"cursor_text_color     {make(acc_h, 0.10, 0.5)}",
        f"url_color             {make(acc_h, max(acc_l, 0.65), max(acc_s, 0.5))}",
        f"selection_background  {make(acc_h, 0.25, 0.35)}",
        f"selection_foreground  {make(ah, 0.92, 0.30)}",
        f"color0   {make(ah, 0.12, min(as_, 0.25))}",
        f"color8   {make(ah, 0.35, min(as_, 0.20))}",
        f"color7   {make(ah, 0.75, 0.25)}",
        f"color15  {make(ah, 0.92, 0.30)}",
    ]
    for n, deg in hues.items():
        lines.append(f"color{n}   {ansi(deg, 0.58, sat)}")
        lines.append(f"color{int(n) + 8}  {ansi(deg, 0.70, sat)}")
    acc = make(acc_h, max(acc_l, 0.65), max(acc_s, 0.5))
    lines += [
        f"active_tab_background    {acc}",
        f"active_tab_foreground    {make(acc_h, 0.10, 0.5)}",
        f"inactive_tab_background  {make(ah, 0.10, min(as_, 0.35))}",
        f"inactive_tab_foreground  {make(ah, 0.60, 0.15)}",
        f"tab_bar_background       {make(ah, 0.06, min(as_, 0.45))}",
        f"active_border_color      {acc}",
        f"inactive_border_color    {make(ah, 0.22, 0.2)}",
    ]
    tmp = OUT + ".tmp"
    with open(tmp, "w") as f:
        f.write("\n".join(lines) + "\n")
    os.replace(tmp, OUT)

    # Reload every running kitty (exact process name match only).
    for pid in filter(str.isdigit, os.listdir("/proc")):
        try:
            if open(f"/proc/{pid}/comm").read().strip() == "kitty":
                os.kill(int(pid), signal.SIGUSR1)
        except OSError:
            pass


if __name__ == "__main__":
    main()
