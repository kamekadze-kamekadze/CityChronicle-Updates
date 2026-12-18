#!/bin/bash
set -euo pipefail
here=$(cd "$(dirname "$0")"; pwd)
repo=$(realpath "$1")
rev=$2
engine=$(realpath "$3")
r=$(mktemp -d "${PROFILE_OUT:-${TMPDIR:-/tmp}}/city043.XXXXXX")
echo "Output: $r"
git -C "$repo" archive "$rev" src | tar -x -C "$r"
git -C "$repo" rev-parse "$rev" | tee "$r/revision.txt"
cp "$here/profile_043.gd" "$r/src/"
sed -i 's/Городская хроника/CityChronicle-QA-043/' "$r/src/project.godot"
export XDG_DATA_HOME="$r/data" XDG_CONFIG_HOME="$r/config" XDG_CACHE_HOME="$r/cache"
export DISPLAY=127.0.0.1:${PROFILE_DISPLAY_NUM:-86} XAUTHORITY="$r/xauth"
export LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2
touch "$XAUTHORITY"; chmod 600 "$XAUTHORITY"; xauth add "$DISPLAY" . "$(openssl rand -hex 16)"
Xorg ":${PROFILE_DISPLAY_NUM:-86}" -config "$here/../profile_041/xorg.conf" -logfile "$r/xorg.log" -listen tcp -nolisten unix -nolisten local -auth "$XAUTHORITY" -noreset > "$r/xorg.stdout" 2>&1 & xp=$!
trap 'kill "$xp" 2>/dev/null || :; wait "$xp" 2>/dev/null || :' EXIT
sleep 1
kill -0 "$xp" || { cat "$r/xorg.stdout"; exit 11; }
"$engine" --headless --audio-driver Dummy --path "$r/src" --import >"$r/import.log" 2>&1
timeout 150 "$engine" --audio-driver Dummy --rendering-method gl_compatibility --resolution 960x540 --path "$r/src" --script res://profile_043.gd 2>&1 | tee "$r/profile.log"
if grep -Eq '^SCRIPT ERROR|^ERROR' "$r/profile.log"; then exit 1; fi
cp "$XDG_DATA_HOME/godot/app_userdata/CityChronicle-QA-043/metrics.log" "$r/metrics.log"
grep -c '^PROFILE ' "$r/metrics.log" | grep -x 7
