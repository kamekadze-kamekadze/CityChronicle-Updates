#!/usr/bin/env bash
set -euo pipefail
# Pinned official engine and matching standard export templates, no third-party installer.
dir="$1"; mode="${2:-build}"
mkdir -p "$dir"
version=4.7.2
origin="https://github.com/godotengine/godot/releases/download/$version-stable"
curl --fail --location --retry 3 --silent --show-error "$origin/Godot_v${version}-stable_linux.x86_64.zip" -o "$dir/godot.zip"
echo "cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4  $dir/godot.zip" | sha256sum -c -
unzip -oq "$dir/godot.zip" -d "$dir"
rm "$dir/godot.zip"
"$dir/Godot_v${version}-stable_linux.x86_64" --version | grep '^4\.7\.2\.stable'
if [[ "$mode" == build ]]; then
 curl --fail --location --retry 3 --silent --show-error "$origin/Godot_v${version}-stable_export_templates.tpz" -o "$dir/templates.tpz"
 echo "f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011  $dir/templates.tpz" | sha256sum -c -
 dest="${XDG_DATA_HOME:?}/godot/export_templates/4.7.2.stable"; mkdir -p "$dest"
 unzip -joq "$dir/templates.tpz" templates/android_release.apk templates/android_debug.apk templates/android_source.zip templates/version.txt -d "$dest"
 grep -q '4.7.2.stable' "$dest/version.txt"
 rm "$dir/templates.tpz"
fi
