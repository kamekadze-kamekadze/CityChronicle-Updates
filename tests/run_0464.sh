#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
shift
root=$(mktemp -d "${TEST_OUT:-/tmp}/cc-0464.XXXXXXXX")
echo "Evidence: $root"
tar --exclude=.godot -C "$repo" -cf - src | tar -xf - -C "$root"
mkdir -p "$root/config" "$root/cache" "$root/data" "$root/src/qa"
export XDG_CONFIG_HOME="$root/config" XDG_CACHE_HOME="$root/cache" XDG_DATA_HOME="$root/data"
cp "$root/src/project.godot" "$root/project.original"
cp "$repo"/tests/*.gd "$root/src/qa/"
for pass in import startup; do
  arg=(--import)
  if test "$pass" = startup; then arg=(--quit-after 15); fi
  timeout 100 "$engine" --headless --audio-driver Dummy --path "$root/src" "${arg[@]}" >"$root/$pass.log" 2>&1 || { cat "$root/$pass.log"; exit 1; }
  if grep -Eq '^SCRIPT ERROR|^ERROR:' "$root/$pass.log"; then cat "$root/$pass.log"; exit 1; fi
  echo "PASS $pass"
done
test_count=0
while read -r script name; do
  if (($#)) && [[ " $* " != *" $script "* ]]; then continue; fi
  sed "s/^config\/name=.*/config\/name=\"$name\"/" "$root/project.original" >"$root/src/project.godot"
  export XDG_DATA_HOME="$root/data/$script"
  mkdir -p "$XDG_DATA_HOME"
  if timeout 70 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$root/src" --script "res://qa/$script.gd" >"$root/$script.log" 2>&1 &&
      grep -Eq '^PASS| PASS$' "$root/$script.log" && ! grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$root/$script.log"; then
    cat "$root/$script.log" | grep -E '^PASS| PASS$'
    test_count=$((test_count+1))
  else cat "$root/$script.log"; echo "FAIL $script"; exit 1; fi
done <<'TESTS'
company_account_0463 CityChronicle-QA-Company-Account
company_money_0464 CityChronicle-QA-Money0464
business_money_ui_0464 CityChronicle-QA-Business-Money-0464
company_money_host_0464 CityChronicle-QA-MoneyHost0464
stair_actions_0464 CityChronicle-QA-Stair-Actions-0464
business_market_0464 CityChronicle-QA-Business-Market-0464
cafe_workplace_0464 CityChronicle-QA-Cafe-Workplace-0464
company_profile_0463 CityChronicle-QA-Company-Profile
company_host_0463 CityChronicle-QA-Company-0463
business_app_0463 CityChronicle-QA-Business-Phone-0463
coffee_shift_visual_0463 CityChronicle-QA-Coffee-Shift-0463
stair_grid_0463 CityChronicle-QA-Stair-Grid-0463
workforce_0463 CityChronicle-QA-Workforce-0463
business_pilot_045 CityChronicle-QA-Business-045
commercial_host_0461 CityChronicle-QA-Commercial-0461
commercial_ui_0461 CityChronicle-QA-Commercial-UI-0461
network_lan_039 CityChronicle-QA-039
phone_043 CityChronicle-QA-Phone-043
phone_economy_045 CityChronicle-QA-Economy-Phone-045
stairs_builder_0462 CityChronicle-QA-Stairs-0462
property_preview_render_0462 CityChronicle-QA-Property-Preview-0462
TESTS
echo "Suites passed: $test_count"
test "$test_count" -gt 0
