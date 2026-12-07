# kde-rice

My KDE Plasma 6 setup (Wayland, floating KWin, Arch/CachyOS). The colours of the whole desktop
follow the animated wallpaper.

![Desktop demo: voice commands and wallpaper-following colours](assets/demo.gif)

*Picking a wallpaper from the switcher: the new one opens with the "grow" transition, and the bar,
title bars, kitty and the panel re-colour themselves to match it.*

- **Quickshell pill bar** (`.config/quickshell`) with: the clock and calendar (click it; right-click
  switches 12h/24h), workspaces, a media pill with album-art glow, tray, notifications (pill, notification
  centre, Discord reply card), wallpaper picker, and an hourly wallpaper shuffle.
- **Wallpaper transitions** like swww: grow, outer, wipe, wave, dots, pixels, slide (random by default;
  `qs ipc call wallpaper demo` shows them all).
- **Wallpaper colours everywhere**: title bars (Klassy), the Plasma panel, Dolphin and kitty are re-themed
  from each new wallpaper (`quickshell/scripts/kde_theme.py`, `kitty_theme.py`).
- **Hey Odysseus** (`hey-odysseus/`): private, offline voice commands.
- Wallpapers: waywallen (Wallpaper Engine scenes from Steam). Window decorations: Klassy.

## Saving

```
./save.sh            # copy the current setup in here and commit
./save.sh --push     # ...and push to GitHub
```

Edit the `FILES` list in `save.sh` to save more. Never saved: Spotify keys and login, Python
environments, caches. `save.sh` refuses to commit if your real Spotify keys turn up in here.

## Restoring

```
./restore.sh --dry-run   # what would change
./restore.sh             # put it back (replaced files go to ~/.local/state/kde-rice-backups/<time>)
```

Then log out and back in. After that:
- Spotify play-by-name: copy your keys into `~/hey-odysseus/spotify.env`, then run
  `~/hey-odysseus/spotify-login`.

## Fresh install

What the rice needs is in `packages/` (Arch / CachyOS). Install it before restoring:

```
sudo pacman -S --needed - < packages/pacman.txt
yay -S --needed - < packages/aur.txt
xargs -a packages/flatpak.txt flatpak install -y flathub
```

Optional: Ollama with a model (`studyOllama` / `studyModel` in `Config.qml`) for the study quiz's marking,
and Tapo bulbs for the lights (`~/hey-odysseus/tapo.env` with `TAPO_EMAIL=` and `TAPO_PASSWORD=`).

Set your own town in `weatherPlace` and your notes folder in `studyVault` (`Config.qml`).

## Not in here

- The wallpapers themselves (Steam Workshop, re-subscribe in Wallpaper Engine).
