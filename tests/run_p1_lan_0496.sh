#!/usr/bin/env bash
# Runs tracked P0 src and the candidate in disposable directories. No signing, push, release or Android.
# Usage: bash tests/run_p1_lan_0496.sh /absolute/path/to/Godot-4.7.2 EMPTY_OUTPUT
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable}")
out=$(realpath -m "${2:?new empty results directory}")
p0=70ca91e0a804663c7cf630774c318ff786326bdb
[[ "$("$engine" --version)" == 4.7.2.stable.official.ed1daf0bf ]]
[[ "$(git -C "$root" rev-parse "$p0^{commit}")" == "$p0" ]]
git -C "$root" merge-base --is-ancestor "$p0" HEAD
mkdir -p "$out"; [[ -z "$(ls -A "$out")" ]] || { echo 'Output must be empty'; exit 2; }
tmp=$(mktemp -d /tmp/cc-p1-lan-run-XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
mkdir "$tmp/p0" "$tmp/p1"
git -C "$root" archive "$p0" src | tar -x -C "$tmp/p0"
# Only tracked names from the current working copy, including the candidate edits.
# No imported caches, unrelated files, APKs, saves, or generated UIDs are copied.
(cd "$root" && git ls-files -z -- src | tar --null -T - -cf -) | tar -xf - -C "$tmp/p1"
export XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/import"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
for v in p0 p1; do
  timeout 900 "$engine" --headless --editor --path "$tmp/$v/src" --import >"$out/$v-import.log" 2>&1
  [[ -s "$tmp/$v/src/.godot/global_script_class_cache.cfg" ]]
  if grep -Eq 'SCRIPT ERROR|^ERROR:' "$out/$v-import.log"; then cat "$out/$v-import.log"; exit 1; fi
done
run() {
  local name=$1 tree=$2 script=$3 expected=$4 delay=$5 baseline=$6 status=0
  mkdir "$tmp/$name"
  XDG_DATA_HOME="$tmp/$name" CC_WRITER_MS="$delay" CC_P1_BASELINE="$baseline" \
    timeout 60 "$engine" --headless --path "$tmp/$tree/src" --script "$root/tests/$script.gd" >"$out/$name.log" 2>&1 || status=$?
  local rc=0; [[ $name == red-350 ]] && rc=1
  if [[ $status -ne $rc ]] || ! grep -q "^$expected" "$out/$name.log" || grep -Eq 'SCRIPT ERROR|^ERROR:|^WARNING:' "$out/$name.log"; then
    cat "$out/$name.log"; exit 1
  fi
  grep "^$expected" "$out/$name.log"
}
for d in 50 350 1000 3000; do run baseline-"$d" p0 lan_guest_p1 BASELINE "$d" 1; done
run red-350 p0 lan_guest_p1 'FAIL First join waited for writer or prematurely ACKed;' 350 0
for d in 50 350 1000 3000; do run candidate-"$d" p1 lan_guest_p1 'PASS LAN_P1 ' "$d" 0; done
run tcp p1 lan_guest_tcp_p1 'PASS LAN_P1_TCP ' 0 0
echo 'P1_LAN_COMPLETE 4 baseline + expected RED + 4 candidate + TCP'
