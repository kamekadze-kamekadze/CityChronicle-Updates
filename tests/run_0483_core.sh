#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Path to Godot 4.7.2 required}")
temp=$(mktemp -d /tmp/cc-0483-core.XXXXXXXX)
echo "Evidence: $temp"
mkdir -p "$temp"/{cache,config,data,src/qa}
tar -C "$repo/src" --exclude=.godot -cf - . | tar -C "$temp/src" -xf -
cp "$repo/tests/"*.gd "$temp/src/qa/"
sed -i 's/^config\/name=.*/config\/name="CityChronicle-Benchmark-QA-481"/;s/^general\/text_to_speech=true/general\/text_to_speech=false/' "$temp/src/project.godot"
export XDG_CONFIG_HOME="$temp/config" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache"
"$engine" --headless --audio-driver Dummy --path "$temp/src" --import >"$temp/import.log" 2>&1
if grep -E '^SCRIPT ERROR|^ERROR:' "$temp/import.log" | grep -v 'Could not create ObjectDB Snapshots directory'; then exit 1; fi
if (($# > 1)); then shift; tests=("$@"); else tests=(benchmark_0481 benchmark_0482 benchmark_controls_0483 benchmark_lifecycle_0481 diagnostics_482); fi
for t in "${tests[@]}"; do
  export XDG_DATA_HOME="$temp/data/$t"
  mkdir -p "$XDG_DATA_HOME"
  timeout 120 "$engine" --headless --audio-driver Dummy --path "$temp/src" --script "res://qa/$t.gd" >"$temp/$t.log" 2>&1 || { cat "$temp/$t.log"; exit 1; }
  if grep -Eq '^SCRIPT ERROR|^ERROR:|^FAIL' "$temp/$t.log"; then cat "$temp/$t.log"; exit 1; fi
  grep -E '^PASS| PASS$' "$temp/$t.log"
done
