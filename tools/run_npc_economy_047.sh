#!/usr/bin/env bash
set -euo pipefail
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
shift
repo=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/config" "$tmp/cache" "$tmp/data" "$tmp/project/qa"
tar --exclude=.godot --exclude='*.tmp' -C "$repo/src" -cf - . | tar -xf - -C "$tmp/project"
cp "$repo/tools/npc_economy_047.gd" "$tmp/project/qa/"
export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data"
if ! timeout 100 "$engine" --headless --audio-driver Dummy --path "$tmp/project" --import >"$tmp/import.log" 2>&1 ||
  grep -Eq 'SCRIPT ERROR|^ERROR:' "$tmp/import.log"; then
  cat "$tmp/import.log"
  exit 1
fi
timeout 260 "$engine" --headless --audio-driver Dummy --path "$tmp/project" --script res://qa/npc_economy_047.gd -- "$@"
