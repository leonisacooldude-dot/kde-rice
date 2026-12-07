#!/bin/sh
# wallstill.sh <id> <type> <file> <preview>: print a still picture of a wallpaper for the transition.
# Videos: their first frame (cached in ~/.cache/qsbar/wallstill). Images: the image itself.
# Scenes / web: their preview picture (smaller, but it's only on screen for a second).
id=$1 type=$2 file=$3 preview=$4
case $type in
    image) echo "$file" ;;
    video)
        dir="${XDG_CACHE_HOME:-$HOME/.cache}/qsbar/wallstill"
        out="$dir/$id.jpg"
        if [ ! -s "$out" ] || [ "$file" -nt "$out" ]; then
            mkdir -p "$dir"
            nice ffmpeg -v error -y -i "$file" -frames:v 1 -vf "scale='min(2560,iw)':-2" -q:v 3 "$out.tmp.jpg" \
                && mv "$out.tmp.jpg" "$out" || { rm -f "$out.tmp.jpg"; echo "$preview"; exit 0; }
        fi
        echo "$out" ;;
    *) echo "$preview" ;;
esac
