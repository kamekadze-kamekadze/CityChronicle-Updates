#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
godot=$(realpath "${1:?pass Godot 4.7.2 executable}")
app=$(mktemp -d "$repo/../cc0481-tools/bench481.XXXXXXXX")
mkdir -p "$app"/{config,data,cache,src/qa}
tar -C "$repo/src" --exclude=.godot -cf - . | tar -C "$app/src" -xf -
cp "$repo"/tests/{benchmark_0481,benchmark_lifecycle_0481}.gd "$app/src/qa/"
sed -i 's/^config\/name=.*/config\/name="CityChronicle-Benchmark-QA-481"/' "$app/src/project.godot"
sed -i 's/^general\/text_to_speech=true/general\/text_to_speech=false/' "$app/src/project.godot"
export XDG_CONFIG_HOME="$app/config" XDG_DATA_HOME="$app/data" XDG_CACHE_HOME="$app/cache"
"$godot" --headless --audio-driver Dummy --path "$app/src" --import >"$app/import.log" 2>&1
if grep -E '^SCRIPT ERROR|^ERROR:' "$app/import.log" | grep -v 'Could not create ObjectDB Snapshots directory'; then exit 1; fi
for t in benchmark_0481 benchmark_lifecycle_0481; do
  "$godot" --headless --audio-driver Dummy --path "$app/src" --script "res://qa/$t.gd" >"$app/$t.log" 2>&1
  cat "$app/$t.log"
  if grep -Eq '^SCRIPT ERROR|^ERROR:|^FAIL' "$app/$t.log"; then exit 1; fi
  grep -q '^PASS' "$app/$t.log"
done
