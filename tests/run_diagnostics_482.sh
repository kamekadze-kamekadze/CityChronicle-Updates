#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Path to Godot 4.7.2 required}")
root=$(mktemp -d)
trap 'rm -rf "$root"' EXIT
mkdir -p "$root/"{benchmark,tests,cache,config,data}
printf 'config_version=5\n[application]\nconfig/name="CityChronicle QA Diagnostics 482"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' > "$root/project.godot"
cp "$repo/src/benchmark/android_metrics_482.gd" "$root/benchmark/"
cp "$repo/tests/diagnostics_482.gd" "$root/tests/"
export XDG_CACHE_HOME="$root/cache" XDG_CONFIG_HOME="$root/config" XDG_DATA_HOME="$root/data"
"$engine" --headless --audio-driver Dummy --path "$root" --script res://tests/diagnostics_482.gd
