#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
shift
workspace=$(mktemp -d /tmp/cc-048.XXXXXXXX)
echo "Evidence: $workspace"
tar --exclude=.godot -C "$repo" -cf - src | tar -xf - -C "$workspace"
mkdir -p "$workspace/src/qa" "$workspace/cache" "$workspace/conf" "$workspace/data"
cp "$repo"/tests/*.gd "$workspace/src/qa"
export XDG_CONFIG_HOME="$workspace/conf" XDG_CACHE_HOME="$workspace/cache"
export XDG_DATA_HOME="$workspace/data/import"
timeout 100 "$engine" --headless --audio-driver Dummy --path "$workspace/src" --import >"$workspace/import.log" 2>&1
if grep -Eq '^SCRIPT ERROR|^ERROR:' "$workspace/import.log"; then cat "$workspace/import.log"; exit 1; fi
cp "$workspace/src/project.godot" "$workspace/project.original"
while read -r script name; do
  if (($#)) && [[ " $* " != *" $script "* ]]; then continue; fi
  sed "s/^config\/name=.*/config\/name=\"$name\"/" "$workspace/project.original" >"$workspace/src/project.godot"
  export XDG_DATA_HOME="$workspace/data/$script"
  mkdir -p "$XDG_DATA_HOME"
  log="$workspace/$script.log"
  if ! timeout 90 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$workspace/src" --script "res://qa/$script.gd" >"$log" 2>&1 || grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$log"; then cat "$log"; exit 1; fi
  grep -E '^PASS|^MEMORY' "$log"
done <<'TESTS'
interior_lighting_0481 CityChronicle-QA-InteriorLighting0481
graphics_048 CityChronicle-QA-Graphics048
graphics_042 CityChronicle-QA-Graphics042
interior_stability_0451 CityChronicle-QA-Interior-Stability-0451
interior_ack_0451 CityChronicle-QA-Home-ACK-0451
TESTS
