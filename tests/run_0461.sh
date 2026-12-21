#!/usr/bin/env bash
# Isolated workspaces. Scope: edited systems, direct dependencies, public updater.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
shift
root=$(mktemp -d "${TEST_OUT:-/tmp}/cc-0461.XXXXXXXX")
printf 'Evidence: %s\n' "$root"
tar --exclude=.godot -C "$repo" -cf - src | tar -xf - -C "$root"
export XDG_CONFIG_HOME="$root/config/import" XDG_CACHE_HOME="$root/cache" XDG_DATA_HOME="$root/data/import"
mkdir -p "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$XDG_DATA_HOME"
if ! timeout 120 "$engine" --headless --audio-driver Dummy --path "$root/src" --import >"$root/import.log" 2>&1 ||
  grep -Eq '^SCRIPT ERROR|^ERROR:' "$root/import.log"; then cat "$root/import.log"; exit 1; fi
if ! timeout 40 "$engine" --headless --audio-driver Dummy --path "$root/src" --quit-after 15 >"$root/startup.log" 2>&1 ||
  grep -Eq '^SCRIPT ERROR|^ERROR:' "$root/startup.log"; then cat "$root/startup.log"; exit 1; fi
printf 'PASS import and main-scene startup\n'
mkdir "$root/src/qa_0461"
cp -a "$repo/tests/"*.gd "$root/src/qa_0461/"
cp "$root/src/project.godot" "$root/project.original"
passed=0 failed=0
wanted=" $* "
while read -r script profile; do
  if (($#)) && [[ "$wanted" != *" $script "* ]]; then continue; fi
  sed "s/^config\/name=.*/config\/name=\"$profile\"/" "$root/project.original" >"$root/src/project.godot"
  export XDG_CONFIG_HOME="$root/config/$script" XDG_DATA_HOME="$root/data/$script"
  mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
  log="$root/$script.log"
  if timeout 65 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$root/src" --script "res://qa_0461/$script.gd" >"$log" 2>&1 &&
    grep -Eq '^PASS| PASS$' "$log" && ! grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$log"; then
    grep -E '^PASS| PASS$' "$log"; passed=$((passed+1))
  else
    cat "$log"; printf 'FAIL %s (%s)\n' "$script" "$log"; failed=$((failed+1))
  fi
done <<'TESTS'
construction_camera_0461 CityChronicle-QA-Camera-0461
construction_editor_0461 CityChronicle-QA-Editor-0461
construction_floors_0461 CityChronicle-QA-Floors-0461
physical_home_0461 CityChronicle-QA-Physical-Home-0461
building_materials_0461 CityChronicle-QA-Materials-0461
commercial_host_0461 CityChronicle-QA-Commercial-0461
commercial_ui_0461 CityChronicle-QA-Commercial-UI-0461
finance_host_045 CityChronicle-QA-Finance-045
family_recovery_0451 CityChronicle-QA-Family-0451
business_pilot_045 CityChronicle-QA-Business-045
construction_draft_046 CityChronicle-QA-Draft-046
construction_revision_046 CityChronicle-QA-Construction-046
construction_cycle_046 CityChronicle-QA-Construction-Cycle-046
construction_home_046 CityChronicle-QA-House-046
interior_stability_0451 CityChronicle-QA-Interior-Stability-0451
interior_ack_0451 CityChronicle-QA-Home-ACK-0451
property_permissions_046 CityChronicle-QA-Permissions-046
property_sale_046 CityChronicle-QA-Property-Sale-046
property_market_ui_046 CityChronicle-QA-Property-Market-UI-046
mortgage_math_046 CityChronicle-QA-Mortgage-046
mortgage_ui_046 CityChronicle-QA-Mortgage-UI-046
save_recovery_040 CityChronicle-QA-040
network_lan_039 CityChronicle-QA-039
TESTS
if ((! $#)) || [[ "$wanted" == *" save_compat_0451 "* ]]; then
  old="$root/old"
  mkdir -p "$old"
  git -C "$repo" archive v0.4.6 src | tar -xf - -C "$old"
  cp "$repo/tests/save_compat_0451.gd" "$old/src/"
  sed -i 's/^config\/name=.*/config\/name="CityChronicle-QA-Upgrade-0451"/' "$old/src/project.godot"
  sed 's/^config\/name=.*/config\/name="CityChronicle-QA-Upgrade-0451"/' "$root/project.original" >"$root/src/project.godot"
  export XDG_CONFIG_HOME="$root/config/migration" XDG_DATA_HOME="$root/data/migration"
  mkdir -p "$XDG_CONFIG_HOME" "$XDG_DATA_HOME"
  log="$root/save_migration_0461.log"
  if timeout 100 "$engine" --headless --audio-driver Dummy --path "$old/src" --import >"$log" 2>&1 &&
    timeout 65 "$engine" --headless --audio-driver Dummy --path "$old/src" --script res://save_compat_0451.gd -- seed >>"$log" 2>&1 &&
    timeout 65 "$engine" --headless --audio-driver Dummy --path "$root/src" --script res://qa_0461/save_compat_0451.gd -- check >>"$log" 2>&1 &&
    [[ "$(grep -c '^PASS save fixture' "$log")" == 2 ]] && ! grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$log"; then
    printf 'PASS published 0.4.6 save migrated to 0.4.6.1 with old business, finance and interior data\n'
    passed=$((passed+1))
  else
    cat "$log"; printf 'FAIL published 0.4.6 save migration\n'; failed=$((failed+1))
  fi
fi
printf 'Result: %d passed, %d failed\n' "$passed" "$failed"
((passed > 0 && failed == 0))
