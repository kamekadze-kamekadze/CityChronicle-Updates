#!/usr/bin/env bash
set -euo pipefail
root=$(mktemp -d)
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Specify Godot 4.7.2 binary}")
mkdir -p "$root/base" "$root/current"
git -C "$repo" archive v0.4.8.2 src | tar -x -C "$root/base"
tar --exclude=.godot -C "$repo" -cf - src | tar -x -C "$root/current"
export XDG_CACHE_HOME="$root/cache" XDG_CONFIG_HOME="$root/config" XDG_DATA_HOME="$root/data"
mkdir -p "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
for stage in base current; do
  p="$root/$stage/src"
  sed -i 's/^config\/name=.*/config\/name="CityChronicle-QA-Migrate-0483"/' "$p/project.godot"
  cp "$repo/tests/saved_activity_0483.gd" "$p/"
  timeout 90 "$engine" --headless --audio-driver Dummy --path "$p" --import >"$root/$stage.log" 2>&1
  timeout 70 "$engine" --headless --audio-driver Dummy --path "$p" --script res://saved_activity_0483.gd -- "$stage" >>"$root/$stage.log" 2>&1 || { cat "$root/$stage.log"; exit 1; }
  if grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$root/$stage.log"; then cat "$root/$stage.log"; exit 1; fi
  grep '^PASS' "$root/$stage.log"
done
