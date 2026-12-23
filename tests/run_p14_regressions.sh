#!/usr/bin/env bash
# Repeat original P0 financial and P1 LAN regressions against P1.4 only.
# Usage: bash tests/run_p14_regressions.sh /path/to/Godot_4.7.2 /new/output/dir
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
out=$(realpath -m "${2:?Empty output directory required}")
p0=70ca91e0a804663c7cf630774c318ff786326bdb
p1=f57fbb58783b7ff2faaa7986e31150ba8498873f
p13=5e3afec3f6f2f5f2390224902c8dfe5e6d2c903b
head=$(git -C "$root" rev-parse HEAD)
branch=$(git -C "$root" symbolic-ref --quiet --short HEAD)
[[ "$branch" == architecture-p14-0496 ]]
git -C "$root" merge-base --is-ancestor "$p13" "$head"
mkdir -p "$out"
[[ -z "$(ls -A "$out")" ]] || { echo 'Output must be empty'; exit 2; }

# The original LAN test guards against accidental access to real user data
# by matching this prefix. Each test gets an independent XDG data directory.
tmp=$(mktemp -d /tmp/cc-p1-lan-p14-XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp"/{cache,config,data,tests}
export XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data/import"
mkdir "$XDG_DATA_HOME"
version=$("$engine" --version)
[[ "$version" == 4.7.2.stable.official.ed1daf0bf ]]

# Snapshot only the tracked source paths, refusing concurrent changes; the
# fingerprint follows the same convention as the original P1 finance runner.
tracked_fingerprint() {
    (cd "$root/src" && git ls-files -z . | LC_ALL=C sort -z |
        xargs -0 -r sha256sum -z | sha256sum | cut -d ' ' -f1)
}
snapshot_fingerprint() {
    (cd "$tmp/src" && find . -type f -printf '%P\0' | LC_ALL=C sort -z |
        xargs -0 -r sha256sum -z | sha256sum | cut -d ' ' -f1)
}
before=$(tracked_fingerprint)
(cd "$root" && git ls-files -z -- src | tar --null --no-recursion -T - -cf -) | tar -xf - -C "$tmp"
source_sha=$(snapshot_fingerprint)
[[ "$before" == "$source_sha" && "$(tracked_fingerprint)" == "$source_sha" &&
    "$(git -C "$root" rev-parse HEAD)" == "$head" ]]
if [[ -n "${P14_EXPECT_SOURCE_SHA256:-}" && "$source_sha" != "$P14_EXPECT_SOURCE_SHA256" ]]; then
    echo "Unexpected candidate source fingerprint: $source_sha"; exit 2
fi

printf 'p0_financial_tests=%s\np1_lan_tests=%s\np13_planner_test=%s\ncandidate_branch=%s\ncandidate_head=%s\ntracked_source_sha256=%s\ngodot=%s\n' \
    "$p0" "$p1" "$p13" "$branch" "$head" "$source_sha" "$version" | tee "$out/metadata.txt"

git -C "$root" show "$p13:tests/p13_decision_parity.gd" > "$tmp/tests/p13_decision_parity.gd"
cp "$root/tests/p14_capacity_parity.gd" "$tmp/tests/p14_capacity_parity.gd"
printf 'capacity_test_sha256=%s\n' "$(sha256sum "$tmp/tests/p14_capacity_parity.gd" | cut -d ' ' -f1)" | tee -a "$out/metadata.txt"
printf 'planner_test_sha256=%s\n' "$(sha256sum "$tmp/tests/p13_decision_parity.gd" | cut -d ' ' -f1)" | tee -a "$out/metadata.txt"
for script in company_transfer_receipt_0465 banking_stress_0465; do
    git -C "$root" show "$p0:tests/$script.gd" > "$tmp/tests/$script.gd"
done
for script in lan_guest_p1 lan_guest_tcp_p1; do
    git -C "$root" show "$p1:tests/$script.gd" > "$tmp/tests/$script.gd"
done

if ! timeout 900 "$engine" --headless --audio-driver Dummy --path "$tmp/src" --editor --import >"$out/import.log" 2>&1 ||
   [[ ! -s "$tmp/src/.godot/global_script_class_cache.cfg" ]] ||
   grep -Eq 'SCRIPT ERROR|Parse Error|^ERROR:' "$out/import.log"; then
    tail -100 "$out/import.log"; exit 1
fi
printf 'P14_IMPORT_OK\n'

run_case() {
    local tag=$1 script=$2 marker=$3 wait_ms=$4 fps=$5
    local -a extra=()
    [[ -z "$fps" ]] || extra=(--fixed-fps "$fps")
    mkdir "$tmp/data/$tag"
    if XDG_DATA_HOME="$tmp/data/$tag" CC_WRITER_MS="$wait_ms" CC_P1_BASELINE=0 \
        timeout 180 "$engine" --headless --audio-driver Dummy "${extra[@]}" --path "$tmp/src" \
        --script "$tmp/tests/$script.gd" >"$out/$tag.log" 2>&1 &&
        grep -q "^$marker" "$out/$tag.log" &&
        ! grep -Eq '^FAIL|SCRIPT ERROR|Parse Error|^ERROR:|^WARNING:' "$out/$tag.log"; then
        grep "^$marker" "$out/$tag.log"
    else
        cat "$out/$tag.log"; return 1
    fi
}

run_case planner-parity p13_decision_parity P13_DECISION_PARITY_PASS 0 ''
run_case capacity-parity p14_capacity_parity P14_CAPACITY_PARITY_PASS 0 ''

for delay in 50 350 1000 3000; do
    run_case "lan-$delay" lan_guest_p1 'PASS LAN_P1 ' "$delay" ''
done
run_case lan-tcp lan_guest_tcp_p1 'PASS LAN_P1_TCP ' 0 ''

# Original P0 finance scripts validate the QA project name before running.
cp "$tmp/src/project.godot" "$tmp/project.original"
while read -r script profile; do
    sed "s/^config\/name=.*/config\/name=\"$profile\"/" "$tmp/project.original" > "$tmp/src/project.godot"
    run_case "$script" "$script" 'PASS' 0 60
done <<'FINANCE'
company_transfer_receipt_0465 CityChronicle-QA-TransferReceipt0465
banking_stress_0465 CityChronicle-QA-BankingStress0465
FINANCE

[[ "$(tracked_fingerprint)" == "$source_sha" && "$(git -C "$root" rev-parse HEAD)" == "$head" ]]
echo 'P14_REGRESSIONS_COMPLETE planner and capacity parity + 4 LAN delays + TCP + 2 original finance suites'
