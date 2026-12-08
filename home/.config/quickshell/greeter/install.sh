#!/bin/bash
# sudo bash ~/.config/quickshell/greeter/install.sh
# Makes the login screen (greetd + ReGreet) follow the wallpaper and bar colours, like the lock screen.
#   - /var/lib/qsbar-greeter: owned by you, so the bar can update the background and colours
#   - /etc/greetd/regreet.toml: this folder's regreet.toml (the old one is kept as regreet.toml.before-qsbar)
#   - /etc/greetd/regreet.css -> /var/lib/qsbar-greeter/regreet.css
# Undo: sudo bash ~/.config/quickshell/greeter/install.sh --undo
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run it with sudo"; exit 1; }
U=${SUDO_USER:?run it with sudo from your own account}
HERE=$(dirname "$(readlink -f "$0")")
DIR=/var/lib/qsbar-greeter

if [ "${1:-}" = "--undo" ]; then
    [ -f /etc/greetd/regreet.toml.before-qsbar ] && mv /etc/greetd/regreet.toml.before-qsbar /etc/greetd/regreet.toml
    [ -L /etc/greetd/regreet.css ] && rm /etc/greetd/regreet.css
    rm -rf "$DIR"
    echo "login screen back to how it was"
    exit 0
fi

install -d -m 755 -o "$U" -g "$U" "$DIR"
[ -f /etc/greetd/regreet.toml.before-qsbar ] || cp -a /etc/greetd/regreet.toml /etc/greetd/regreet.toml.before-qsbar
install -m 644 "$HERE/regreet.toml" /etc/greetd/regreet.toml
[ -e /etc/greetd/regreet.css ] && [ ! -L /etc/greetd/regreet.css ] && mv /etc/greetd/regreet.css /etc/greetd/regreet.css.before-qsbar
ln -sfn "$DIR/regreet.css" /etc/greetd/regreet.css
sudo -u "$U" python3 -I "$HERE/../scripts/greeter.py" --from-cache || echo "(the background fills in the next time the wallpaper changes)"
echo "done: the login screen now follows your wallpaper. Undo: sudo bash $0 --undo"
