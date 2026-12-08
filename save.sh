#!/bin/bash
# ./save.sh            copy the rice into this repo and commit it (push with: git push)
# ./save.sh --push     ...and push to GitHub
#
# Everything is copied into home/, laid out exactly like your home folder, so restore.sh can put it
# straight back. Add a file or folder to FILES to start saving it too.
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

FILES=(
    # ── Quickshell bar (bar, calendar, notifications, wallpaper colours) ──
    .config/quickshell/
    .config/autostart/qsbar.desktop
    .config/autostart/spotify-launcher.desktop
    .config/autostart/kitty.desktop
    .config/spicetify/Themes/Wallpaper/
    .config/spicetify/Extensions/
    .config/spicetify/CustomApps/
    # ── Hey Odysseus voice commands (code only: no keys, no tokens, no venv) ──
    hey-odysseus/
    .config/systemd/user/hey-odysseus-lights-lock.service
    # ── KDE look and behaviour ──
    .config/kdeglobals
    .config/kwinrc
    .config/kwinrulesrc
    .config/klassy/klassyrc
    .config/klassy/windecopresetsrc
    .config/breezerc
    .config/plasmarc
    .config/plasmashellrc
    .config/plasma-org.kde.plasma.desktop-appletsrc
    .config/kglobalshortcutsrc
    .config/kcminputrc
    .config/kscreenlockerrc
    .config/powerdevilrc
    .local/share/plasma/shells/qsbar.lockscreen/
    .config/systemd/user/plasma-kwin_wayland.service.d/
    .config/spectaclerc
    # ── Apps ──
    .config/kitty/kitty.conf
    .config/kitty/campfire.conf
    .config/kitty/wallpaper-theme.conf
    .config/dolphinrc
    .config/fastfetch/
    .config/easyeffects/
    .config/autostart/org.waywallen.waywallen.desktop
    .var/app/org.waywallen.waywallen/config/waywallen/config.toml
    .var/app/org.waywallen.waywallen/config/waywallen/waywallen.conf
    .config/pipewire/pipewire.conf.d/          # audio crackle fix (min quantum 1024)
)

# System settings (outside home): setup.sh puts them back with sudo.
SYSTEM=(
    /etc/greetd/config.toml                                # login screen: ReGreet in cage
    /etc/systemd/system/ollama.service.d/override.conf    # Ollama on the Tailscale address, its own models folder
    /etc/systemd/system/paccache.service.d/keep1.conf     # pacman cache: keep 1 version
    /etc/ufw/user.rules /etc/ufw/user6.rules              # firewall rules
)

# Never saved: secrets, generated files, caches. (Names, matched in every saved folder.)
EXCLUDE=(
    --exclude=__pycache__/ --exclude=.venv/ --exclude=.git/
    --exclude=spotify.env --exclude='*.env' --exclude=/sounds/ --exclude='*token*' --exclude='*.json.tmp'
    --exclude='*.bak' --exclude='*.before-*' --exclude='*-backup'
)

mkdir -p home
for f in "${FILES[@]}"; do
    src="$HOME/$f"
    if [ ! -e "$src" ]; then echo "  skip (missing): ~/$f"; continue; fi
    mkdir -p "home/$(dirname "${f%/}")"
    # -L: copy what a symlink points at
    rsync -aL --delete "${EXCLUDE[@]}" "$src" "home/${f%/}$( [ -d "$src" ] && echo / )"
done

rm -rf system; for f in "${SYSTEM[@]}"; do
    if [ -r "$f" ]; then mkdir -p "system$(dirname "$f")"; cp "$f" "system$f"; else echo "  skip (missing): $f"; fi
done

# Spotify keys: keep the file's shape, never the values.
printf '# Spotify search keys (see hey-odysseus/README.md). Stays on this PC.\nSPOTIFY_CLIENT_ID=\nSPOTIFY_CLIENT_SECRET=\n' \
    > home/hey-odysseus/spotify.env.example

# What's installed, so a fresh system can get the same apps back.
mkdir -p packages
pacman -Qqen > packages/pacman.txt           # official repos, installed on purpose
pacman -Qqem > packages/aur.txt              # AUR / built locally
flatpak list --app --columns=application 2>/dev/null | sort -u > packages/flatpak.txt || true
# VS Code extensions (folder names are publisher.name-version[-platform])
ls "$HOME/.vscode-oss/extensions" 2>/dev/null | grep -v '\.json$' \
    | sed -E 's/-[0-9]+\.[0-9]+\.[0-9]+.*$//' | sort -u > packages/vscode.txt || true

# Safety net: refuse to commit if your real Spotify keys/tokens, Tapo password, or a private key, ended up in here.
SECRETS=()
while IFS='=' read -r k v; do [ -n "${v:-}" ] && [[ $k == SPOTIFY_* ]] && SECRETS+=("$v"); done \
    < <(grep -E '^SPOTIFY_' "$HOME/hey-odysseus/spotify.env" 2>/dev/null || true)
while IFS='=' read -r k v; do [ -n "${v:-}" ] && SECRETS+=("${v//\"/}"); done \
    < <(grep -E '^TAPO_PASSWORD' "$HOME/hey-odysseus/tapo.env" 2>/dev/null || true)
for t in "$HOME"/.local/state/hey-odysseus/*.json; do
    [ -f "$t" ] && SECRETS+=($(grep -oE '"(token|refresh)": *"[^"]{20,}"' "$t" | sed -E 's/.*"([^"]+)"$/\1/' || true))
done
for v in "${SECRETS[@]}"; do
    if grep -rqF -- "$v" home packages system; then echo "!! a Spotify/Tapo secret ended up in the repo, not committing"; exit 1; fi
done
if grep -rlE "BEGIN (RSA|OPENSSH|EC) PRIVATE KEY" home packages system; then echo "!! private key above, not committing"; exit 1; fi

git add -A
if git diff --cached --quiet; then
    echo "nothing changed since the last save"
else
    git commit -qm "Save rice $(date '+%Y-%m-%d %H:%M')" && echo "saved: $(git log -1 --format='%h %s')"
fi
[ "${1:-}" = "--push" ] && git push -q && echo "pushed"
exit 0
