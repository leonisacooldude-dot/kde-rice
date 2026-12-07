#!/usr/bin/env python3
"""Lyrics for the media card (MediaCard.qml), from LRCLIB (lrclib.net: free, no key).

    lyrics.py ARTIST TITLE ALBUM LENGTH_SECONDS

Prints JSON:
    {"synced": [[seconds, "line"], ...] or null,   # timed lines, if LRCLIB has them
     "plain": "all the words" or "",
     "instrumental": bool}
or  {"error": "..."}.

Only the artist, title, album and length are sent. Results (and "not found") are cached in
~/.cache/qsbar/lyrics, so each song is only looked up once (not found: tried again after a day).
"""
import hashlib
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://lrclib.net/api"
UA = "qsbar-lyrics/1.0 (Quickshell bar)"
CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "qsbar", "lyrics")
RETRY_MISSING = 24 * 3600


def get(path, params):
    url = f"{API}/{path}?{urllib.parse.urlencode(params)}"
    req = urllib.request.Request(url, headers={"User-Agent": UA})
    try:
        with urllib.request.urlopen(req, timeout=8) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


def parse_lrc(text):
    """'[01:02.34] words' -> [[62.34, 'words'], ...], sorted. Lines can carry several stamps."""
    out = []
    stamp = re.compile(r"\[(\d+):(\d+(?:\.\d+)?)\]")
    for raw in (text or "").splitlines():
        stamps = stamp.findall(raw)
        if not stamps:
            continue
        words = stamp.sub("", raw).strip()
        for m, s in stamps:
            out.append([round(int(m) * 60 + float(s), 2), words])
    out.sort(key=lambda x: x[0])
    return out


def clean_title(t):
    # "Song - Remastered 2011", "Song (feat. X)" -> "Song", for the second try.
    t = re.sub(r"\s+-\s+.*(remaster|version|live|edit|mix|mono|stereo).*$", "", t, flags=re.I)
    t = re.sub(r"\s*[\(\[](feat|ft|with)\.?\s[^\)\]]*[\)\]]", "", t, flags=re.I)
    return t.strip()


def lookup(artist, title, album, length):
    if length > 0:   # exact match needs the length
        params = {"artist_name": artist, "track_name": title, "album_name": album, "duration": round(length)}
        try:
            hit = get("get", params)
        except urllib.error.HTTPError:
            hit = None
        if hit:
            return hit

    # Fuzzy: search and take the closest length, preferring timed lyrics.
    best, best_score = None, None
    for t in dict.fromkeys([title, clean_title(title)]):
        for res in get("search", {"track_name": t, "artist_name": artist}) or []:
            d = abs((res.get("duration") or 0) - length) if length > 0 else 0
            if length > 0 and d > 8:
                continue
            score = (0 if res.get("syncedLyrics") else 1, d)
            if best_score is None or score < best_score:
                best, best_score = res, score
        if best:
            break
    return best


def main():
    if len(sys.argv) < 5:
        print(json.dumps({"error": "usage: lyrics.py ARTIST TITLE ALBUM LENGTH"}))
        return
    artist, title, album = sys.argv[1], sys.argv[2], sys.argv[3]
    try:
        length = float(sys.argv[4])
    except ValueError:
        length = 0.0
    if not title:
        print(json.dumps({"error": "Nothing playing"}))
        return

    key = hashlib.sha1(f"{artist}\0{title}\0{album}\0{round(length)}".lower().encode()).hexdigest()
    path = os.path.join(CACHE, key + ".json")
    try:
        with open(path) as f:
            cached = json.load(f)
        if not cached.get("missing") or time.time() - cached.get("at", 0) < RETRY_MISSING:
            print(json.dumps(cached))
            return
    except (OSError, ValueError):
        pass

    try:
        hit = lookup(artist, title, album, length)
    except Exception:
        print(json.dumps({"error": "Couldn't reach LRCLIB"}))
        return

    if hit:
        out = {
            "synced": parse_lrc(hit.get("syncedLyrics")) or None,
            "plain": (hit.get("plainLyrics") or "").strip(),
            "instrumental": bool(hit.get("instrumental")),
        }
    else:
        out = {"synced": None, "plain": "", "instrumental": False, "missing": True, "at": time.time()}

    os.makedirs(CACHE, exist_ok=True)
    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        json.dump(out, f)
    os.replace(tmp, path)
    print(json.dumps(out))


if __name__ == "__main__":
    main()
