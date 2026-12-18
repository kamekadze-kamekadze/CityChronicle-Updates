#!/usr/bin/env bash
set -euo pipefail
here=$(cd "$(dirname "$0")"; pwd)
repo=$(realpath "$1")
rev=$2
engine=$(realpath "$3")
r=$(mktemp -d "$(printenv PROFILE_OUT || echo /tmp)/city044-render.XXXXXX")
echo "Output: $r"
if [[ $rev = WORKTREE ]]; then tar --exclude=.godot -C "$repo" -cf - src | tar -xf - -C "$r"
else git -C "$repo" archive "$rev" src | tar -xf - -C "$r"; fi
cp "$here/characters.gd" "$r/src/"
cp "$here/editor.gd" "$r/src/"
sed -i 's/Городская хроника/CityChronicle-QA-044-Render/' "$r/src/project.godot"
export XDG_DATA_HOME="$r/data" XDG_CONFIG_HOME="$r/config" XDG_CACHE_HOME="$r/cache"
export DISPLAY=127.0.0.1:89 XAUTHORITY="$r/xauth" LIBGL_ALWAYS_SOFTWARE=1 LP_NUM_THREADS=2
touch "$XAUTHORITY"; chmod 600 "$XAUTHORITY"; xauth add "$DISPLAY" . "$(openssl rand -hex 16)"
Xorg :89 -config "$here/../profile_041/xorg.conf" -logfile "$r/xorg.log" -listen tcp -nolisten unix -auth "$XAUTHORITY" -noreset >"$r/xorg.stdout" 2>&1 & xp=$!
trap 'kill "$xp" 2>/dev/null || :; wait "$xp" 2>/dev/null || :' EXIT
sleep 1
kill -0 "$xp" || { cat "$r/xorg.stdout"; exit 11; }
"$engine" --headless --audio-driver Dummy --path "$r/src" --import >"$r/import.log" 2>&1
timeout 120 "$engine" --audio-driver Dummy --rendering-method gl_compatibility --resolution 960x540 --path "$r/src" --script res://characters.gd 2>&1 | tee "$r/run.log"
if grep -Eq '^SCRIPT ERROR|^ERROR' "$r/run.log"; then exit 1; fi
if [[ $(printenv PROFILE_EDITOR || :) == 1 ]]; then
	timeout 90 "$engine" --audio-driver Dummy --rendering-method gl_compatibility --resolution 960x540 --path "$r/src" --script res://editor.gd 2>&1 | tee "$r/editor.log"
	if grep -Eq '^SCRIPT ERROR|^ERROR' "$r/editor.log"; then exit 1; fi
fi
