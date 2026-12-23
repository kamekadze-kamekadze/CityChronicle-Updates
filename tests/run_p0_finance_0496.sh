#!/usr/bin/env bash
# Isolated regression suite for existing finance tests with legacy QA profile names.
# Requires a successful clean Godot 4.7.2 import in src/.godot.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
out=$(realpath -m "${2:?New output directory required}")
mkdir -p "$out"
test -z "$(ls -A "$out")" || { echo "Output directory must be empty"; exit 2; }
git -C "$root" diff --exit-code f26bf72a1bbe7196fbb36dcb94c475a7cb58021f -- src
test -d "$root/src/.godot/imported"
tmp=$(mktemp -d /tmp/cc-p0-finance-XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
cp -a "$root/src" "$tmp/src"
cp "$tmp/src/project.godot" "$tmp/project.original"
mkdir -p "$tmp/cache" "$tmp/config" "$tmp/data"
export XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
[[ "$("$engine" --version)" == 4.7.2.* ]] || { echo "Wrong Godot version"; exit 2; }
while read -r script profile; do
    sed "s/^config\/name=.*/config\/name=\"$profile\"/" "$tmp/project.original" > "$tmp/src/project.godot"
    data="$tmp/data/$script"; mkdir "$data"
    if XDG_DATA_HOME="$data" timeout 150 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$tmp/src" --script "$root/tests/$script.gd" > "$out/$script.log" 2>&1 &&
       grep -q '^PASS' "$out/$script.log" && ! grep -Eq '^FAIL|SCRIPT ERROR|^ERROR:' "$out/$script.log"; then
        grep '^PASS' "$out/$script.log"
    else
        cat "$out/$script.log"; exit 1
    fi
done <<'TESTS'
company_transfer_receipt_0465 CityChronicle-QA-TransferReceipt0465
banking_stress_0465 CityChronicle-QA-BankingStress0465
TESTS
echo "P0_FINANCE_COMPLETE 2"
