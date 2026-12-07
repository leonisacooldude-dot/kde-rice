# Hey Odysseus

Private voice commands. Say **"hey Odysseus, next wallpaper"** (or "hey Odysseus", wait for the
chime, then the command) and it runs the matching line in `commands.toml`.

Everything runs on this PC. A small voice detector watches the mic. Only when someone is talking
does Whisper (base.en, CPU) turn that bit into text. Anything that doesn't start with
"hey Odysseus" is dropped straight away and never saved. Only commands listed in
`commands.toml` can run.

## Using it

- The middle of the bar shows **Listening…**, then what it heard with ✓, or ✗ "Didn't catch that".
- **Mute:** say "hey Odysseus, stop listening", or right-click the pill. The mic is really closed
  while muted (the recorder stops). A mic-off icon sits next to the bell; click it to listen again.
- **Edit commands:** `commands.toml` (the format is explained at the top). Then
  `systemctl --user restart hey-odysseus`.

## Commands

| Say | Does |
|---|---|
| next / previous / shuffle wallpaper | wallpaper switcher |
| do not disturb (on/off) | bar notifications |
| open Discord / Spotify / terminal | focuses it if already open |
| pause, play, skip, previous song | Spotify (or whatever's playing) |
| play my playlist *…*, play my liked songs | **your own** playlists only, matched by name |
| play *name* | your playlist if the name matches, else a song |
| play the song *…* [by *artist*], play the album *…* | Spotify search |
| volume up / down, volume 40, mute | default output |
| lights on / off, brighter, dim the lights, lights 40 | your Tapo bulbs (`./lights`) |
| make the lights red, blue lights, lights warm | colours from `lights.toml` |
| movie mode, party lights, relax scene, night mode | scenes from `lights.toml` |
| match the music / stop following the music / album lights (toggle) | each new Spotify song sets the bulbs to its cover's colours |
| match the wallpaper | bulbs take the wallpaper colours once |
| lock the screen, take a screenshot | |
| stop listening, cancel / never mind | |

## One-time steps

**Spotify songs by name:**
1. Go to https://developer.spotify.com/dashboard, log in, and press **Create app**.
2. Use any name. For the redirect URI use `http://127.0.0.1:8888/callback` (step 4 uses it).
   Tick **Web API** and save.
3. Open the app's **Settings**, then copy the Client ID and Client secret into `~/hey-odysseus/spotify.env`.
4. Run `~/hey-odysseus/spotify-login` once and log in in the browser. This lets it **play without
   touching the app**: full-screen lyrics and other views stay as they are, the same as controlling
   it from your phone. Spotify only allows this on Premium.

Without step 4, or without Premium, it still plays by "opening" the song, which jumps the app to its page.
A song plays and then carries on with the rest of its album. Undo the login: delete
`~/.local/state/hey-odysseus/spotify-user.json`.

**Lights:** the Tapo app's *Me → Tapo Lab → Third-Party Compatibility* must stay on (without it the bulbs
use TP-Link's newer TPAP login, which python-kasa can't do yet). Your Tapo login is in `tapo.env` (only you can read it).
`./lights find` looks for the bulbs again if the router gives them new addresses; reserving their
addresses in the router avoids that. `./lights --help` lists everything. Colours/scenes: `lights.toml`.
Music follow runs as `hey-odysseus-lights-follow` (a temporary user unit); any other lights command stops it.

**Lights and the lock screen:** `hey-odysseus-lights-lock.service` (user service, on by default)
turns the bulbs off when you lock the screen and puts each one back as it was when you unlock
(album colours too). Switch off in lights.toml: `off_when_locked` / `on_when_unlocked`.
`systemctl --user disable --now hey-odysseus-lights-lock` stops it completely.

## Service

```
systemctl --user status hey-odysseus      # running?
journalctl --user -u hey-odysseus -f      # what it matched (only after "hey Odysseus")
systemctl --user disable --now hey-odysseus   # turn it off completely
```

## Testing (no mic, nothing runs)

```
.venv/bin/python odysseus.py --say "turn the volume up a bit" --dry-run --no-bar
.venv/bin/python odysseus.py --file clip.wav --dry-run --debug     # 16 kHz mono wav
```

`--model small.en` is more accurate. It's about 0.8 s per command instead of 0.3 s, and uses
760 MB of RAM instead of about 250 MB. To use it, add `--model small.en` to ExecStart in
`~/.config/systemd/user/hey-odysseus.service`.

Bar side: `~/.config/quickshell/services/Voice.qml`, `modules/VoicePill.qml`, `modules/VoiceMuted.qml`.
The service talks to it with `qs ipc call voice status <listening|ok|fail|idle> <text>`.
