#!/bin/bash
# ./install-apps.sh    install every app in packages/ on a fresh Arch system (asks for your password)
#
# Order: official repos (pacman) -> AUR (yay, installed first if missing) -> Flatpaks -> VS Code extensions.
# Anything it can't find is listed at the end instead of stopping the whole run.
# Run it before ./restore.sh. Safe to run again: what's already installed is skipped.
set -uo pipefail
cd "$(dirname "$(readlink -f "$0")")"
[ "$EUID" != 0 ] || { echo "run it as yourself, not with sudo (it asks when it needs to)"; exit 1; }
list() { [ -f "packages/$1" ] && grep -v '^\s*$' "packages/$1" | sort -u; }
NOTFOUND=()

# 1. Official repos. Steam and the lib32 packages need [multilib] turned on in /etc/pacman.conf.
if ! grep -q '^\[multilib\]' /etc/pacman.conf; then
    echo "!! [multilib] is off: Steam and lib32-* won't be found."
    echo "   Uncomment the [multilib] lines in /etc/pacman.conf (sudo nano /etc/pacman.conf), then run this again."
    read -rp "   Carry on without them? [y/N] " a; [ "$a" = y ] || exit 1
fi
sudo pacman -Sy
mapfile -t WANT < <(comm -12 <(list pacman.txt) <(pacman -Slq | sort -u))
mapfile -t MISS < <(comm -23 <(list pacman.txt) <(pacman -Slq | sort -u))
NOTFOUND+=("${MISS[@]/#/pacman: }")
echo "== ${#WANT[@]} packages from the official repos"
sudo pacman -Su --needed "${WANT[@]}" || echo "!! pacman stopped: fix the message above and run this again"

# 2. AUR. yay first, if it isn't there.
if ! command -v yay >/dev/null; then
    echo "== installing yay"
    sudo pacman -S --needed git base-devel
    T=$(mktemp -d); git clone -q https://aur.archlinux.org/yay-bin.git "$T/yay-bin" && (cd "$T/yay-bin" && makepkg -si)
    rm -rf "$T"
fi
if command -v yay >/dev/null && [ -s packages/aur.txt ]; then
    AUR=()
    for p in $(list aur.txt); do
        if pacman -Qq "$p" >/dev/null 2>&1; then continue
        elif yay -Si --aur "$p" >/dev/null 2>&1; then AUR+=("$p")
        else NOTFOUND+=("aur: $p (built on this PC, not in the AUR)"); fi
    done
    echo "== ${#AUR[@]} packages from the AUR"
    [ ${#AUR[@]} -gt 0 ] && { yay -S --needed "${AUR[@]}" || echo "!! yay stopped: fix the message above and run this again"; }
fi

# 3. Flatpaks (for you only, from Flathub).
if command -v flatpak >/dev/null && [ -s packages/flatpak.txt ]; then
    flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    echo "== Flatpaks"
    for a in $(list flatpak.txt); do
        flatpak info "$a" >/dev/null 2>&1 && continue
        flatpak install --user -y --noninteractive flathub "$a" >/dev/null 2>&1 && echo "   $a" || NOTFOUND+=("flatpak: $a (not on Flathub: get it from its website)")
    done
fi

# 4. VS Code extensions.
if command -v code >/dev/null && [ -s packages/vscode.txt ]; then
    echo "== VS Code extensions"
    for e in $(list vscode.txt); do code --install-extension "$e" >/dev/null 2>&1 && echo "   $e" || NOTFOUND+=("vscode: $e"); done
fi

echo
if [ ${#NOTFOUND[@]} -gt 0 ]; then
    echo "Couldn't install these (look them up by hand):"; printf '   %s\n' "${NOTFOUND[@]}"; echo
fi
cat <<'EOF'
Next:
  ./restore.sh                      put the rice (settings, bar, themes) back
  Spotify theme: open Spotify once (it downloads itself), close it, then:
      spicetify config current_theme Wallpaper color_scheme wallpaper && spicetify backup apply
  Steam games, Minecraft worlds, Firefox profile and your files aren't in here: copy them from your backup.
EOF
