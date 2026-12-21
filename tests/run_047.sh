#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "${1:?Godot 4.7.2 executable required}")
shift
root=$(mktemp -d "${TEST_OUT:-/tmp}/cc-047.XXXXXXXX")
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
npc_life_047 CityChronicle-QA-NPCLife047
npc_capacity_0471 CityChronicle-QA-NPCCapacity0471
npc_alternatives_0472 CityChronicle-QA-NPCAlternatives0472
npc_service_0471 CityChronicle-QA-NPCService0471
npc_avoidance_0471 CityChronicle-QA-NPCAvoidance0471
npc_city_flow_0471 CityChronicle-QA-NPCCityFlow0471
npc_employment_047 CityChronicle-QA-NPCEmployment047
npc_recruitment_047 CityChronicle-QA-NPCRecruitment047
npc_hire_host_047 CityChronicle-QA-NPCHireHost047
npc_housing_047 CityChronicle-QA-NPCHousing047
npc_rent_host_047 CityChronicle-QA-NPCRent047
npc_social_047 CityChronicle-QA-NPCSocial047
npc_business_047 CityChronicle-QA-NPCBusiness047
npc_business_host_047 CityChronicle-QA-Npc-Cafe-047
npc_authority_047 CityChronicle-QA-NPCAuthority047
npc_navigation_047 CityChronicle-QA-NPCNav047
npc_visual_047 CityChronicle-QA-NPCVisual047
npc_posture_047 CityChronicle-QA-NPCPosture047
npc_phone_047 CityChronicle-QA-NPCPhone047
profile_npc_host_047 CityChronicle-QA-NPC-HostProfile047
company_money_0464 CityChronicle-QA-Money0464
company_money_host_0464 CityChronicle-QA-MoneyHost0464
banking_stress_0465 CityChronicle-QA-BankingStress0465
network_lan_039 CityChronicle-QA-039
TESTS
echo "Suites passed: $test_count"
test "$test_count" -gt 0
