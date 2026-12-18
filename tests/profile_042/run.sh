#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")"; pwd)
repo=$(realpath "$1")
rev=$2
engine=${3:-"$here/Godot_v4.7.2-stable_linux.x86_64"}
r=$(mktemp -d "$here/run.XXXXXX")
echo "Output: $r"
git -C "$repo" archive "$rev" src | tar -x -C "$r"
git -C "$repo" rev-parse "$rev" | tee "$r/revision.txt"
cp "$here/profile_042.gd" "$r/src/"
sed -i 's/Городская хроника/CityChronicle-QA-042/' "$r/src/project.godot"
export XDG_DATA_HOME="$r/data" XDG_CONFIG_HOME="$r/config" XDG_CACHE_HOME="$r/cache"
export DISPLAY=127.0.0.1:${PROFILE_DISPLAY_NUM:-86} XAUTHORITY="$r/xauth"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2
touch "$XAUTHORITY"; chmod 600 "$XAUTHORITY"; xauth add "$DISPLAY" . "$(openssl rand -hex 16)"
Xorg ":${PROFILE_DISPLAY_NUM:-86}" -config "$here/../profile_041/xorg.conf" -logfile "$r/xorg.log" -listen tcp -nolisten unix -nolisten local -auth "$XAUTHORITY" -noreset > "$r/xorg.stdout" 2>&1 & xp=$!
trap 'kill "$xp" 2>/dev/null || :' EXIT
sleep 1
kill -0 "$xp" || { cat "$r/xorg.stdout"; exit 11; }
"$engine" --headless --path "$r/src" --import >"$r/import.log" 2>&1
timeout 120 "$engine" --rendering-method gl_compatibility --resolution 960x540 --path "$r/src" --script res://profile_042.gd -- "${4:-baseline}" 2>&1 | tee "$r/profile.log"
grep -c '^PROFILE ' "$r/profile.log" | grep -x 2
