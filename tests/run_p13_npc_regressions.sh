#!/usr/bin/env bash
# Original NPC regression suites against exact candidate snapshot; isolated saves.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable}")
out=$(realpath -m "${2:?empty output directory}")
base=f57fbb58783b7ff2faaa7986e31150ba8498873f
git -C "$root" merge-base --is-ancestor "$base" HEAD
tmp=$(mktemp -d /tmp/cc-p13-npc-qa-XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$out" "$tmp/tests"
[[ -z "$(ls -A "$out")" ]]
[[ "$("$engine" --version)" == 4.7.2.stable.official.ed1daf0bf ]]
if [[ "${P13_QA_BASELINE:-0}" == 1 ]]; then
  git -C "$root" archive "$base" src | tar -xf - -C "$tmp"
else
  (cd "$root" && git ls-files -z -- src | tar --null -T - -cf -) | tar -xf - -C "$tmp"
fi
# Copy only derived imports from an identical set of assets. All candidate scripts above copied from tracked files.
cp -a "$root/src/.godot" "$tmp/src/.godot"
fingerprint() { (cd "$1" && find . -path './.godot' -prune -o -type f -print0 | LC_ALL=C sort -z | xargs -0 -r sha256sum -z | sha256sum | cut -d ' ' -f1); }
printf 'base=%s\nhead=%s\nsource_sha256=%s\ngodot=%s\n' "$base" "$(git -C "$root" rev-parse HEAD)" "$(fingerprint "$tmp/src")" "$("$engine" --version)" > "$out/metadata.txt"
# All QA scripts are original pinned parent blobs; the user save directory never accessed.
failed=0
for name in npc_life_047 npc_capacity_0471 npc_alternatives_0472 npc_service_0471 npc_city_flow_0471 npc_employment_047 npc_recruitment_047 npc_business_047 npc_night_0492; do
  git -C "$root" show "$base:tests/$name.gd" > "$tmp/tests/$name.gd"
  mkdir "$tmp/data/$name"
  if XDG_DATA_HOME="$tmp/data/$name" timeout 180 "$engine" --headless --audio-driver Dummy --path "$tmp/src" --script "$tmp/tests/$name.gd" > "$out/$name.log" 2>&1 && grep -q '^PASS' "$out/$name.log" && ! grep -Eq '^FAIL|SCRIPT ERROR|^ERROR:' "$out/$name.log"; then
    grep '^PASS' "$out/$name.log"
  else
    cat "$out/$name.log"; echo "QA_LOG_CHECK_FAILED $name"; failed=$((failed+1))
  fi
done
echo "P13_NPC_REGRESSION_COMPLETE 9 log_failures=$failed"
[[ $failed == 0 ]]
