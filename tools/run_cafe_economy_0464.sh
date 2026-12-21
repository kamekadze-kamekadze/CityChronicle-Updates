#!/usr/bin/env bash
# Export only public baseline source; isolation prevents touching any real save.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?pass Godot 4.7.2 executable}")
base=${2:-698ab27ae77831dc843240da021143d8cad286ca}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
git -C "$repo" archive "$base" src | tar -x -C "$tmp"
mkdir "$tmp/cache" "$tmp/data" "$tmp/config"
export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data"
cp "$repo/tools/cafe_economy_0464.gd" "$tmp/src/"
import_log="$tmp/import.log"
"$engine" --headless --path "$tmp/src" --audio-driver Dummy --import > "$import_log" 2>&1 || { cat "$import_log"; exit 1; }
if grep -Eq '^ERROR:|^SCRIPT ERROR:' "$import_log"; then cat "$import_log"; exit 1; fi
"$engine" --headless --path "$tmp/src" --audio-driver Dummy --script res://cafe_economy_0464.gd
