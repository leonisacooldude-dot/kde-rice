#!/usr/bin/env python3
"""Colours for the bar from a wallpaper preview.

    palette.py <image> [strips]  ->  {"strips": ["#rrggbb", ...], "accent": "#rrggbb", "accent2": "#rrggbb"}

strips: the image cut into vertical slices, left to right. Each slice's colour is an
average that leans towards its vivid pixels, so it doesn't turn to mud.
accent / accent2: the two most vivid colours of the whole image.
"""
import colorsys, json, sys
from PIL import Image


def vividness(r, g, b):
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    return s * (1 - abs(l - 0.5) * 1.6)


def hexc(c):
    return "#%02x%02x%02x" % tuple(int(v) for v in c)


def main():
    path, n = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 5
    img = Image.open(path)
    img.seek(0)                                   # first frame of a gif
    img = img.convert("RGB").resize((n * 12, 36), Image.BOX)
    w, h = img.size
    px = img.load()

    strips = []
    for i in range(n):
        tot = [0.0, 0.0, 0.0]; wsum = 0.0
        for x in range(i * w // n, (i + 1) * w // n):
            for y in range(h):
                c = px[x, y]
                k = 0.05 + vividness(*c) ** 2 * 4   # vivid pixels count much more
                tot = [t + v * k for t, v in zip(tot, c)]; wsum += k
        strips.append(hexc([t / wsum for t in tot]))

    pal = img.quantize(10, method=Image.Quantize.MEDIANCUT).convert("RGB").getcolors(10000)
    ranked = sorted((vividness(*c), c) for _, c in pal)[::-1]
    accent = ranked[0][1]
    # second accent: vivid but a clearly different hue from the first
    h0 = colorsys.rgb_to_hls(*(v / 255 for v in accent))[0]
    accent2 = next((c for _, c in ranked[1:]
                    if min(abs(colorsys.rgb_to_hls(*(v / 255 for v in c))[0] - h0), 1 - abs(colorsys.rgb_to_hls(*(v / 255 for v in c))[0] - h0)) > 0.08),
                   ranked[min(1, len(ranked) - 1)][1])
    print(json.dumps({"strips": strips, "accent": hexc(accent), "accent2": hexc(accent2)}))


if __name__ == "__main__":
    main()
