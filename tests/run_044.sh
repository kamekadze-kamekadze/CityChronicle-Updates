#!/usr/bin/env bash
set -eu
repo=$(cd "$(dirname "$0")/.." && pwd)
engine=$(realpath "$1")
r=$(mktemp -d "$(printenv TEST_OUT || echo /tmp)/city044-test.XXXXXX")
echo "Output: $r"
tar --exclude=.godot -C "$repo" -cf - src | tar -xf - -C "$r"
export XDG_CONFIG_HOME="$r/config" XDG_CACHE_HOME="$r/cache" XDG_DATA_HOME="$r/import-data"
"$engine" --headless --audio-driver Dummy --path "$r/src" --import >"$r/import.log" 2>&1
if grep -Eq '^SCRIPT ERROR|^ERROR:' "$r/import.log"; then cat "$r/import.log"; exit 1; fi
cp "$repo/tests/"*.gd "$r/src/"
cp "$r/src/project.godot" "$r/project.orig"
failed=0
while read -r script project; do
	sed "s/^config\/name=.*/config\/name=\"$project\"/" "$r/project.orig" >"$r/src/project.godot"
	export XDG_DATA_HOME="$r/data/$script" XDG_CONFIG_HOME="$r/config/$script"
	log="$r/$script.log"
	if timeout 55 "$engine" --headless --audio-driver Dummy --fixed-fps 60 --path "$r/src" --script "res://$script.gd" >"$log" 2>&1 &&
		grep -Eq '^PASS| PASS$' "$log" && ! grep -Eq '^FAIL|^SCRIPT ERROR|^ERROR:' "$log"; then
		grep -E '^PASS| PASS$' "$log"
	else
		echo "FAIL $script ($log)"
		failed=1
	fi
done <<'TESTS'
stability CityChronicle-QA-038
stage_three CityChronicle-QA-038
economy_039 CityChronicle-QA-Economy-039
network_policy_039 CityChronicle-QA-039
network_lan_039 CityChronicle-QA-039
network_relay_039 CityChronicle-QA-039
prices_040 CityChronicle-QA-Prices-040
save_recovery_040 CityChronicle-QA-040
save_ui_040 CityChronicle-QA-UI-040
save_profile_040 CityChronicle-QA-Profile-040
city_batch_041 CityChronicle-QA-City-041
furniture_preview_041 CityChronicle-QA-Furniture-041
interior_lifecycle_041 CityChronicle-QA-Interior-041
graphics_042 CityChronicle-QA-Graphics-042
ui_043 CityChronicle-QA-UI-043
phone_043 CityChronicle-QA-Phone-043
catalog_043 CityChronicle-QA-Catalog-043
catalog_044 CityChronicle-QA-Catalog-044
characters_044 CityChronicle-QA-Characters-044
character_world_044 CityChronicle-QA-044
wardrobe_044 CityChronicle-QA-044
interior_characters_0441 CityChronicle-QA-Interior-0441
crowd_visual_0441 CityChronicle-QA-Crowd-0441
crowd_walk_0442 CityChronicle-QA-Crowd-0442
locomotion_rig_0442 CityChronicle-QA-Rig-0442
locomotion_0442 CityChronicle-QA-Locomotion-0442
career_host_045 CityChronicle-QA-Career-045
career_routes_045 CityChronicle-QA-Career-Routes-045
career_progress_045 CityChronicle-QA-Career-Progress-045
bank_products_045 CityChronicle-QA-Bank-045
transfers_045 CityChronicle-QA-Transfers-045
business_pilot_045 CityChronicle-QA-Business-045
finance_host_045 CityChronicle-QA-Finance-045
network_economy_045 CityChronicle-QA-Network-Economy-045
phone_economy_045 CityChronicle-QA-Economy-Phone-045
workwear_0451 CityChronicle-QA-Workwear-0451
career_shift_0451 CityChronicle-QA-Career-Shift-0451
family_recovery_0451 CityChronicle-QA-Family-0451
bank_history_0451 CityChronicle-QA-Bank-History-0451
interior_ack_0451 CityChronicle-QA-Home-ACK-0451
interior_stability_0451 CityChronicle-QA-Interior-Stability-0451
construction_revision_046 CityChronicle-QA-Construction-046
construction_draft_046 CityChronicle-QA-Draft-046
construction_home_046 CityChronicle-QA-House-046
property_permissions_046 CityChronicle-QA-Permissions-046
construction_cycle_046 CityChronicle-QA-Construction-Cycle-046
mortgage_math_046 CityChronicle-QA-Mortgage-046
mortgage_ui_046 CityChronicle-QA-Mortgage-UI-046
property_sale_046 CityChronicle-QA-Property-Sale-046
property_market_ui_046 CityChronicle-QA-Property-Market-UI-046
commercial_host_0461 CityChronicle-QA-Commercial-0461
commercial_ui_0461 CityChronicle-QA-Commercial-UI-0461
TESTS
exit "$failed"
