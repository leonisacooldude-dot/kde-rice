#!/bin/bash
# ./restore.sh              put the saved rice back (your current files are backed up first)
# ./restore.sh --dry-run    only list what would change
#
# Installing the apps themselves is separate: ./install-apps.sh first (README.md "Fresh install").
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

# rsync isn't on a fresh Arch install; stop here instead of "restoring" nothing
command -v rsync >/dev/null || { echo "restore.sh needs rsync: sudo pacman -S rsync" >&2; exit 1; }

if [ "${1:-}" = "--dry-run" ]; then
    rsync -ain --exclude=spotify.env.example home/ "$HOME/" | grep -v '/$' || echo "nothing would change"
    exit 0
fi

# 1. Back up whatever is there now, then copy the saved files over it.
BACKUP="$HOME/.local/state/kde-rice-backups/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"
rsync -a --exclude=spotify.env.example --backup --backup-dir="$BACKUP" home/ "$HOME/"
echo "restored (anything it replaced is in $BACKUP)"

# 2. Voice commands: rebuild the Python environment and turn the service on.
if command -v uv >/dev/null; then
    ( cd "$HOME/hey-odysseus"
      [ -f spotify.env ] || { printf 'SPOTIFY_CLIENT_ID=\nSPOTIFY_CLIENT_SECRET=\n' > spotify.env; chmod 600 spotify.env; }
      [ -d .venv ] || { uv venv -q --python 3.12 .venv && uv pip install -q --python .venv/bin/python faster-whisper numpy rapidfuzz python-kasa; } )
    mkdir -p "$HOME/.config/systemd/user"
    ln -sf "$HOME/hey-odysseus/hey-odysseus.service" "$HOME/.config/systemd/user/hey-odysseus.service"
    systemctl --user daemon-reload
    systemctl --user enable -q --now hey-odysseus.service && echo "hey-odysseus running"
else
    echo "uv isn't installed: skipping the voice commands (sudo pacman -S uv, then run this again)"
fi

# 3. Reload what can be reloaded safely. Plasma's panel/look needs a log out and back in.
qdbus6 org.kde.KWin /KWin reconfigure 2>/dev/null || true
if command -v qs >/dev/null; then qs kill 2>/dev/null || true; qs -d >/dev/null 2>&1 && echo "bar restarted"; fi
echo
echo "Done. Log out and back in to load the panel, colours and window decorations."
