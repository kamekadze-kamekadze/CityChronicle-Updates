#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot executable}")
out=$(realpath -m "${2:?Output directory}")
renderer=${3:-gl_compatibility}
temp=$(mktemp -d /tmp/cc-0483-visual.XXXXXXXX)
echo "Evidence: $temp"
mkdir -p "$temp"/{cache,config,data,src/qa} "$out"
tar --exclude=.godot -C "$repo/src" -cf - . | tar -C "$temp/src" -xf -
cp "$repo/tests/capture_benchmark_0483.gd" "$temp/src/qa/"
sed -i 's/^config\/name=.*/config\/name="CityChronicle-QA-Visual-483"/;s/^general\/text_to_speech=true/general\/text_to_speech=false/' "$temp/src/project.godot"
export XDG_CONFIG_HOME="$temp/config" XDG_DATA_HOME="$temp/data" XDG_CACHE_HOME="$temp/cache" CC483_CAPTURE="$out"
"$engine" --headless --audio-driver Dummy --path "$temp/src" --import >"$out/import.log" 2>&1
if grep -E '^SCRIPT ERROR|^ERROR:' "$out/import.log" | grep -v 'Could not create ObjectDB Snapshots directory'; then exit 1; fi
driver=opengl3; [[ "$renderer" == gl_compatibility ]] || driver=vulkan
timeout 600 "$engine" --display-driver x11 --rendering-method "$renderer" --rendering-driver "$driver" --audio-driver Dummy --resolution 960x540 --path "$temp/src" --script res://qa/capture_benchmark_0483.gd >"$out/render.log" 2>&1
if grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$out/render.log"; then cat "$out/render.log"; exit 1; fi
grep '^PASS' "$out/render.log"
