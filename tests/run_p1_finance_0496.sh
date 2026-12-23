#!/usr/bin/env bash
# Exercise the original 0465 finance suites against a P1 candidate snapshot.
# Usage: bash tests/run_p1_finance_0496.sh /path/to/Godot_4.7.2 /new/output/dir
# Requires a successful Godot 4.7.2 import in src/.godot.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
base=70ca91e0a804663c7cf630774c318ff786326bdb
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
out=$(realpath -m "${2:?New output directory required}")
branch=$(git -C "$root" symbolic-ref --quiet --short HEAD)
[[ "$branch" == architecture-p1-0496 ]] || { echo "Expected architecture-p1-0496, found $branch"; exit 2; }
git -C "$root" merge-base --is-ancestor "$base" HEAD || { echo "Candidate does not descend from verified P0"; exit 2; }
test -d "$root/src/.godot/imported" || { echo "Import src with Godot 4.7.2 first"; exit 2; }
mkdir -p "$out"
test -z "$(ls -A "$out")" || { echo "Output directory must be empty"; exit 2; }

tmp=$(mktemp -d /tmp/cc-p1-finance-XXXXXX)
trap 'rm -rf -- "$tmp"' EXIT
mkdir -p "$tmp/cache" "$tmp/config" "$tmp/data" "$tmp/tests"
export XDG_CACHE_HOME="$tmp/cache" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data"
version=$("$engine" --version)
[[ "$version" == 4.7.2.* ]] || { echo "Wrong Godot version: $version"; exit 2; }
head=$(git -C "$root" rev-parse HEAD)
cp -a "$root/src" "$tmp/src"
cp "$tmp/src/project.godot" "$tmp/project.original"

# Fingerprint paths and contents of the exact source snapshot used by the
# process, before changing the temporary application name. Import cache is
# derived and excluded. This records uncommitted candidate files as well.
fingerprint() {
    (cd "$1" && find . -path './.godot' -prune -o -type f -print0 |
        LC_ALL=C sort -z | xargs -0 -r sha256sum -z | sha256sum | cut -d ' ' -f1)
}
source_sha=$(fingerprint "$tmp/src")
[[ $(fingerprint "$root/src") == "$source_sha" && $(git -C "$root" rev-parse HEAD) == "$head" ]] ||
    { echo "Source changed while taking candidate snapshot"; exit 2; }
if [[ -n "${P1_FINANCE_SOURCE_SHA256:-}" && "$P1_FINANCE_SOURCE_SHA256" != "$source_sha" ]]; then
    echo "Unexpected candidate source fingerprint: $source_sha"
    exit 2
fi
printf 'p0_base=%s\ncandidate_branch=%s\ncandidate_head=%s\nsource_sha256=%s\ngodot=%s\n' \
    "$base" "$branch" "$head" "$source_sha" "$version" | tee "$out/metadata.txt"

while read -r script profile; do
    # Use the unchanged regressions as committed in verified P0, not local edits.
    git -C "$root" show "$base:tests/$script.gd" > "$tmp/tests/$script.gd"
    sed "s/^config\/name=.*/config\/name=\"$profile\"/" "$tmp/project.original" > "$tmp/src/project.godot"
    data="$tmp/data/$script"; mkdir "$data"
    if XDG_DATA_HOME="$data" timeout 150 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$tmp/src" --script "$tmp/tests/$script.gd" > "$out/$script.log" 2>&1 &&
       grep -q '^PASS' "$out/$script.log" && ! grep -Eq '^FAIL|SCRIPT ERROR|^ERROR:' "$out/$script.log"; then
        grep '^PASS' "$out/$script.log"
    else
        cat "$out/$script.log"; exit 1
    fi
done <<'TESTS'
company_transfer_receipt_0465 CityChronicle-QA-TransferReceipt0465
banking_stress_0465 CityChronicle-QA-BankingStress0465
TESTS
echo "P1_FINANCE_COMPLETE 2"
