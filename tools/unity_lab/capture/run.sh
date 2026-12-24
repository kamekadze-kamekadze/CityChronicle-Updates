#!/usr/bin/env bash
# Usage: GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 ./run.sh /new/output/folder [--geometry]
# Never opens production main_scene or user data, and does not export an APK.
set -euo pipefail
umask 077
tool=$(cd "$(dirname "$0")" && pwd)
repo=$(git -C "$tool" rev-parse --show-toplevel)
sha=3b5d9c4846e669707ceda636c38cb2a28fdb6f9e
g=$(realpath "${GODOT_BIN:?pinned Godot executable required}")
"$g" --version | grep -q '^4\.7\.2\.stable\.official\.'
out=$(realpath -m "${1:?new output directory required}")
# Refuse existing output or paths in the working tree. A failed run remains inspectable.
[[ ! -e "$out" && "$out" != "$repo" && "$out" != "$repo/"* ]] || { echo 'new external destination required' >&2; exit 2; }
[[ $# -eq 1 || ( $# -eq 2 && $2 == --geometry ) ]] || exit 2
mkdir -p "$out"
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/citychronicle-district-ci" XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" CAPTURE_OUT="$out"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME" "$tmp/project"
git -C "$repo" archive "$sha:src" | tar -x -C "$tmp/project"
touch "$tmp/project/.district050-staging"
git -C "$repo" show "$sha:tools/050_district_lab/stage.py" >"$tmp/stage.py"
python3 -B "$tmp/stage.py" "$tmp/project" "$sha"
if [[ ${2:-} == --geometry ]]; then
    cp "$tool/../assets/export_object.gd" "$tmp/project/_unity_export.gd"
    export CROSS_EXPORT_SCRIPT=res://_unity_export.gd
else
    unset CROSS_EXPORT_SCRIPT
fi
"$g" --headless --editor --path "$tmp/project" --import >"$out/import.log" 2>&1
if grep -E 'SCRIPT ERROR|Parse Error|Compilation failed|^ERROR:' "$out/import.log"; then exit 1; fi
run() {
    local script=$1 mark=$2
    "$g" --headless --render-thread safe --fixed-fps 60 --resolution 2712x1220 --path "$tmp/project" --script "$tool/$script.gd" -- --city-050-district-ci --district-variant=stream >"$out/$script.log" 2>&1
    if grep -E 'SCRIPT ERROR|Parse Error|Compilation failed|^ERROR:' "$out/$script.log"; then exit 1; fi
    grep -E "^PASS $mark" "$out/$script.log"
}
run record 'source capture'
python3 -B "$tool/pack_trace.py" "$out" "$out/replay.json.gz" | tee "$out/capture-validation.json"
run playback 'native replay'
run prebound 'prebound native replay'
