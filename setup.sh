#!/bin/bash
# ./setup.sh    fresh Arch install -> this PC: every app, the rice, and the system settings.
#
# Run it as yourself (it asks for your password when it needs it). Safe to run again.
# What it can't do (logins, keys, your files, BIOS...) is in MANUAL.md.
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")"
[ "$EUID" != 0 ] || { echo "run it as yourself, not with sudo (it asks when it needs to)"; exit 1; }
step() { printf '\n\033[1m== %s\033[0m\n' "$*"; }
LEFT=()   # things to finish by hand, printed at the end

# 1. Steam and the lib32 packages need [multilib].
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
    step "Turning on [multilib] (for Steam)"
    sudo cp /etc/pacman.conf /etc/pacman.conf.before-rice
    sudo sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
fi
grep -q '^\[cachyos' /etc/pacman.conf || LEFT+=("no CachyOS repo: its packages are in the 'couldn't install' list above (MANUAL.md: Before)")

# 2. Apps.
step "Apps"
./install-apps.sh

# 3. The rice (bar, KDE look, voice commands, app settings).
step "Rice"
./restore.sh

# 4. System settings, saved by save.sh in system/.
if [ -d system ]; then
    step "System settings"
    ( cd system && find . -type f ) | while read -r f; do
        f=${f#.}
        [ -f "$f" ] && ! sudo cmp -s "system$f" "$f" && sudo cp "$f" "$f.before-rice"
        sudo install -Dm644 "system$f" "$f" && echo "   $f"
    done
    # Ollama keeps its models where the saved override says; that folder must exist and be Ollama's.
    m=$(grep -ohP 'OLLAMA_MODELS=\K[^"]+' system/etc/systemd/system/ollama.service.d/*.conf 2>/dev/null | tail -1)
    [ -n "$m" ] && pacman -Qq ollama >/dev/null 2>&1 && sudo install -d -o ollama -g ollama "$m"
fi
sudo systemctl daemon-reload

# 5. Services (only the ones whose app is installed).
step "Services"
pacman -Qq sddm >/dev/null 2>&1 && sudo systemctl disable -q sddm 2>/dev/null
for u in NetworkManager bluetooth greetd tailscaled ollama ufw cronie avahi-daemon fstrim.timer paccache.timer; do
    systemctl cat "$u" >/dev/null 2>&1 && sudo systemctl enable -q "$u" && echo "   $u"
done
command -v ufw >/dev/null && sudo ufw --force enable >/dev/null

# 6. Login screen in the wallpaper's colours.
if [ -f "$HOME/.config/quickshell/greeter/install.sh" ] && command -v regreet >/dev/null; then
    step "Login screen"
    sudo bash "$HOME/.config/quickshell/greeter/install.sh"
fi

# 7. Spotify + the Wallpaper theme. Spotify downloads itself; Spicetify needs it to have run once.
if command -v spotify-launcher >/dev/null && command -v spicetify >/dev/null; then
    step "Spotify theme"
    spotify-launcher --no-exec
    spicetify config current_theme Wallpaper color_scheme wallpaper extensions adblock.js custom_apps marketplace >/dev/null
    if spicetify backup apply -n; then python3 -I "$HOME/.config/quickshell/scripts/spotify-theme.py" --from-cache 2>/dev/null || true
    else LEFT+=("Spotify theme: open Spotify once, close it, then: spicetify backup apply"); fi
fi

step "Done"
[ ${#LEFT[@]} -gt 0 ] && printf '   %s\n' "${LEFT[@]}"
echo "   Reboot, then go through MANUAL.md (logins, keys, your files)."
