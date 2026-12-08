# Quickshell bar for KDE Plasma

Floating "pill" bar on top of KWin. Run `qs` (reloads live when you save).

- `Config.qml`: colours, sizes, icons, commands. Start here.
- `Bar.qml`: layout (which pill goes where).
- `modules/`: one file per pill.
- `services/KWin.qml` + `kwin/qsbar.js`: desktops + window title. KWin has no
  Wayland protocol for these, so the bar loads `qsbar.js` into KWin, which
  reports state over D-Bus, and the bar overhears it with `dbus-monitor`.

Wallpaper colours: `Theme.qml` samples the waywallen wallpaper (`scripts/palette.py`)
and recolours the bar, kitty (`scripts/kitty_theme.py`) and the KDE title bars
and Dolphin (`scripts/kde_theme.py`: title bars = a copy of your colour scheme with only
the title-bar colours changed, applied as "WallpaperA"/"WallpaperB"; Dolphin = its own
see-through scheme "WallpaperDolphin", which shows on Dolphin's next start; panel = a
Plasma Style "Wallpaper A/B" that borrows klassy-dark's graphics with wallpaper colours).
Switches in `Config.qml`. Undo: set the switches false, `plasma-apply-colorscheme BreezeDark`, `plasma-apply-desktoptheme klassy-dark`,
and in Dolphin pick Settings > Window Colour Scheme > KvCyan (what it used before).

Shuffle: a random wallpaper every hour (`wallpaperShuffle*` in `Config.qml`), skipping
Wallpaper Engine's built-in defaults and still images; each one shows once before repeats, and the hour
restarts whenever you change wallpaper. Now: `qs ipc call wallpaper shuffle`.

Transitions: switching from the picker, shuffle, next/previous or voice reveals the new wallpaper with
grow, outer, wipe, wave, dots, pixels or slide (`wallpaperTransition*` in `Config.qml`; "random" picks
one each time, "none" turns it off). `WallpaperTransition.qml` shows a still of the new wallpaper
(a video's first frame, from `scripts/wallstill.sh`, cached in ~/.cache/qsbar/wallstill) just above
the wallpaper and below all windows, reveals it with `shaders/wallswap.frag`, switches waywallen under
it, then fades it away. After editing the shader: `/usr/lib/qt6/bin/qsb --qt6 -o shaders/wallswap.frag.qsb shaders/wallswap.frag`.
`next`/`previous` are now the bar's own (random / the one before), not waywallen's queue.
Try them: `qs ipc call wallpaper transitions` (list), `qs ipc call wallpaper transition dots`
(one, on a random wallpaper), `qs ipc call wallpaper demo` (all of them in turn, each named in a notification).

Notifications: the bar is the notification server. New ones show as a pill in the middle
of the bar (click: open · right-click: hide); the bell opens the centre (right-click: Do not
disturb). Clicking a Discord notification opens the reply card: type, Enter, and the bar
copies it, opens that chat in Discord, brings Discord forward and pastes (you press Enter;
`notifReplyAutoSend` in `Config.qml` sends it too). Discord can't take replies from
notifications directly, hence the paste (`scripts/paste.py`, a short-lived virtual keyboard).
`qs ipc call notifications toggle|dnd|clear|reply`.
Plasma's own notifications are turned off for this (System Tray Settings > Entries >
Notifications). Undo: set it back to "Shown when relevant", then
`systemctl --user restart plasma-plasmashell` (backup of the old panel config:
`~/.config/plasma-org.kde.plasma.desktop-appletsrc.before-qs-notifications`).

Mouse: workspaces click/scroll · volume scroll / click mute / right-click mixer ·
media scroll = prev/next · tray left/middle/right · picker copies hex to clipboard.

Autostart:
`printf '[Desktop Entry]\nType=Application\nName=Quickshell bar\nExec=qs\n' > ~/.config/autostart/qsbar.desktop`
Stop: `qs kill`. Unload the KWin helper:
`busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting unloadScript s qsbar`

## Clock and calendar

- **Click the clock** to open the calendar (Calendar.qml). Change month with ‹ › or the scroll wheel. Click the month name to go back to today. Esc or a click outside closes it.
- **Right-click the clock** to switch between 24-hour and 12-hour time. Your choice is saved in `~/.local/state/quickshell/by-shell/*/clock.json`. `Config.clock24h` is only the first-run default.
- From a terminal or shortcut: `qs ipc call clock calendar`, `qs ipc call clock format`.

Weather: a small icon next to the desktop numbers (hover for the temperature, click for the card), and
`WeatherCard.qml`, which slides down out of the middle of the bar: now, the next 24 hours, 6 days.
Set `weatherPlace` in `Config.qml` (a town, or "lat,lon"). Data from Open-Meteo (free, no key) via
`scripts/weather.py`; only the place name (once) and its coordinates are sent. `qs ipc call weather open`
(also close, toggle, refresh); "hey Odysseus, what's the weather" opens it and it hides after 15 s.

## Lock screen

KDE's own lock screen (so it still locks properly), restyled to match: a big clock over the current
wallpaper (video wallpapers play, scene wallpapers show their preview), weather and now-playing pills, and on
mouse move / key press the avatar, a password pill and Sleep / Switch User buttons over a blur.

- Lives in `~/.local/share/plasma/shells/qsbar.lockscreen` (only `contents/lockscreen`; anything else falls
  back to the normal Plasma shell). The unlock logic is KDE's, copied unchanged from plasma-workspace 6.8.
- KWin starts the lock screen, so only KWin is pointed at it:
  `~/.config/systemd/user/plasma-kwin_wayland.service.d/qsbar-lockscreen.conf` (takes effect after logging in again).
- `services/LockData.qml` writes `~/.cache/qsbar/lockdata.qml` (wallpaper, colours, weather, 12/24h) for it.
  Turn off with `lockScreenFollowsBar` in `Config.qml`.
- Preview without locking: `/usr/lib/kscreenlocker_greet --testing --shell qsbar.lockscreen` (your password closes it).
- If a Plasma update ever breaks it, KDE falls back to its plain built-in lock screen. Stuck anyway: Ctrl+Alt+F3,
  log in, `loginctl unlock-sessions`. Undo: delete the `.conf` above and log in again.

Lyrics: while the screen is locked, the bar fetches the song's synced lyrics (LRCLIB, same as the
mini player) into `~/.cache/qsbar/locklyrics.qml`, and the lock screen shows three lines above the
music pill, timed from the player. They stay (dimmer) when the lock screen dozes. Off: `lockScreenLyrics`.

## Login screen

The first login screen after boot (greetd + ReGreet) matches too: the current wallpaper, blurred,
a big clock, and the login card and buttons in the bar's colours. `scripts/greeter.py` rewrites the
background and `regreet.css` in `/var/lib/qsbar-greeter` whenever the wallpaper changes (from
`services/LockData.qml`). One-time setup: `sudo bash ~/.config/quickshell/greeter/install.sh`
(undo: `... install.sh --undo`). Settings (greeting, 12/24h clock): `greeter/regreet.toml`, then run
the install again.

## Spotify

Spotify follows the wallpaper too, through Spicetify's "Wallpaper" theme (`~/.config/spicetify/Themes/Wallpaper`):
the bar's colours and font, rounder outlined panels, a pill-shaped player, accent play button and progress bar.
`scripts/spotify-theme.py` writes the theme's `color.ini` and Spotify's `colors.css` whenever the wallpaper
changes (from `services/LockData.qml`), and the theme's `theme.js` fades Spotify to the new colours within a few
seconds, no restart. Shapes: `user.css` in the theme folder, then `spicetify refresh`. Keep Spotify's own font:
delete the font block at the top of `user.css`. After a Spotify update: `spicetify backup apply`.
Undo: `spicetify config current_theme caelestia color_scheme "" && spicetify apply`.

## OLED care (burn-in)

The main monitor is an OLED, so nothing bright sits still for long:

- **Bar:** steps a few pixels around inside its window every 3 minutes (the window itself never moves, so
  apps don't resize), and fades to 25% after 3 minutes without keyboard or mouse (even if a video is playing).
  `oledBarDrift`, `oledBarDimAfter`, `oledBarDimOpacity` in `Config.qml`.
- **Lock screen:** the clock, prompt and pills drift in a slow figure-8 (±20 px, one lap per 8 minutes). After 20 s
  untouched only a 40% clock stays over a darkened wallpaper. Timings are in `LockScreenUi.qml` (search "OLED care").
- **Screen:** dims after 5 minutes idle, turns off after 10, and 1 minute after locking
  (`~/.config/powerdevilrc`, same as System Settings → Power Management). The PC sleeps after 30 minutes.

## Lights

The bulb pill (right side) shows the colour the Tapo lights are now; an outline means they're off.
Left click: all on/off · scroll: brightness · right click: the lights card.

The card has a colour wheel, brightness, a warm-to-cool white slider, your scenes from
`~/hey-odysseus/lights.toml`, an "album colours" switch, and each bulb with its own switch.
Click a bulb's name so the wheel only changes that one (click more to add them, "All" to go back).
⚡ blinks a bulb so you can see which one it is; ✎ renames it (on the bulb itself, so the Tapo app
shows the new name too). While the card is open, `lights serve` keeps a connection open so the wheel is
instant. `qs ipc call lights card` (also: toggle, open, close) or "hey Odysseus, lights card".
Settings: `lightsInBar`, `lightsScrollStep` in Config.qml.

## Study mode

Book button in the tools pill (or "hey Odysseus, study mode" / `qs ipc call study toggle`):
- a **Study** desktop with Obsidian on your vault (it's removed again when you stop; its windows move back)
- do not disturb, the lights' `focus` scene (`relax` in breaks), your playlist and links if you set them
- a **timer pill** next to the tools: 25 min focus, 5 min break, a 15 min break every 4th.
  Left click: pause · middle click: skip to the next part · right click: the quiz card.
- Stopping puts the lights, desktop and notifications back and adds a line to today's Study log note.

**Quiz card** (right click the book or the timer, or "hey Odysseus, quiz me"): a question from your own
notes (Concepts/Studies with a Question and My answer, due ones first). Write what you remember,
Ctrl+Enter, and the local model (Ollama, `studyOllama` / `studyModel`) marks it against your note.
Then 1–5 for how well you knew it: that saves `confidence` + `reviewed` and logs it in the Study log.
No model (blank `studyOllama`) or no answer: it just shows your note.
Settings: the `study*` lines in Config.qml. Note: reloading the bar mid-session forgets the timer
(press the book twice to tidy up).

## Mini player and lyrics
Visualiser: cava bars fill the space after the song title in the media pill (`mediaVisualiser` in `Config.qml`).
The same cava feed (`services/AudioLevel.qml`, `scripts/cava-glow.conf`) makes Spotify's glow pulse with the
music (`glowReactive`, `glowReactAmount`). cava only runs while something is playing.


- **Click the song** (cover or title) in the media pill to open `MediaCard.qml`: cover, song / artist / album,
  a progress bar (click or drag to seek, scroll = 5 s), shuffle · previous · play/pause · next · repeat, and lyrics.
- Lyrics come from LRCLIB (free, no key) via `scripts/lyrics.py`; only artist, title, album and length are sent,
  and results are cached in `~/.cache/qsbar/lyrics`. Timed lyrics light up line by line; click a line to jump there.
  Scroll them yourself and they follow the song again a few seconds later.
- Several players (Spotify + Firefox…): chips at the top pick which one the bar and card control.
- Keys while open: Space play/pause, ←/→ 5 s, Esc closes. `qs ipc call media toggle` (also open, close).
- Settings: `media*` in `Config.qml` (width, lyrics on/off, height, how early a line lights up, blurred cover).

