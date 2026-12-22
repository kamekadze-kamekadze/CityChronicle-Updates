#!/usr/bin/env bash
set -euo pipefail
export ANDROID_HOME="$RUNNER_TEMP/citychronicle-android-sdk"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
trusted="$(realpath "$1")"; candidate="$(realpath "$2")"; dest="$(realpath -m "$3")"
# Real local Git ancestry with fake Release and network: no public writes.
python "$trusted/tools/release_ci/test_publish_recovery.py"
python "$trusted/tools/release_ci/test_provider_manifest.py"
req="$(python "$trusted/tools/release_ci/request.py" "$trusted/.github/citychronicle-release-request.json")"
version=$(jq -r .version <<<"$req"); code=$(jq -r .code <<<"$req"); sha=$(jq -r .commit <<<"$req")
[[ "$(git -C "$candidate" rev-parse HEAD)" == "$sha" ]]
grep -Eq "^const CODE = $code$" "$candidate/src/updates.gd"
grep -Fx "const VERSION = \"$version\"" "$candidate/src/updates.gd"
mode=$(jq -r .mode <<<"$req")
current=$(jq -r .message "$trusted/update-v2.json" | jq -r .code)
if [[ "$mode" == release ]]; then
  ((code>current))
  python "$trusted/tools/release_ci/report_asset.py" "$candidate" "$version" "$dest/engineering-report.html"
else
  ((code>=current))
fi
dir="$RUNNER_TEMP/cc-build"; mkdir -p "$dir" "$dest"
export XDG_DATA_HOME="$dir/data" XDG_CACHE_HOME="$dir/cache" XDG_CONFIG_HOME="$dir/config"
mkdir -p "$XDG_DATA_HOME" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME/godot"
export JAVA_HOME="${JAVA_HOME_21_X64:?}"; export PATH="$JAVA_HOME/bin:$PATH"
"$trusted/tools/release_ci/install_sdk.sh"
"$trusted/tools/release_ci/install_engine.sh" "$dir/engine" build
godot="$dir/engine/Godot_v4.7.2-stable_linux.x86_64"
cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.7.tres" <<CONFIG
[gd_resource type="EditorSettings" format=3]
[resource]
export/android/java_sdk_path = "$JAVA_HOME"
export/android/android_sdk_path = "$ANDROID_HOME"
CONFIG
if ((code>=82)); then
  [[ "$sha" =~ ^[0-9a-f]{40}$ && "${GITHUB_RUN_ID:?}" =~ ^[0-9]+$ ]]
  jq -n --arg sha "$sha" --arg run "$GITHUB_RUN_ID" --arg version "$version" --argjson code "$code" '{source_commit:$sha,ci_run:$run,version:$version,version_code:$code}' > "$candidate/src/build_identity.json"
fi
timeout 600 "$godot" --headless --editor --path "$candidate/src" --import > "$dir/import.log" 2>&1
if grep -E 'SCRIPT ERROR|Parse Error|Compilation failed' "$dir/import.log"; then exit 4; fi
tests=(adaptive_gpu_0491 performance_metrics_0491 npc_animation_pacing_0491 save_command_contention_0491)
if ((code>=81)); then tests+=(android_apk_installer_0493 android_update_button_0493 android_report_storage_0486); fi
if ((code>=82)); then tests+=(world_presentation_cache_0494 domestic_commit_0494 pending_save_reply_0494 skyline_scale_0494 monitor_cause_0494 monitor_scope_index_0494 hair_template_0494 vehicle_pose_0494 original_taxi_door_049 npc_night_visual_0492 nav_catalog_guard_0494 nav_catalog_equivalence_0494 legacy_visual_lifecycle_0494 quality_refresh_scope_0494); fi
for test in "${tests[@]}"; do
  # The test must remain present; later versions may add dedicated test suites.
  test -f "$candidate/tests/$test.gd"
  profile="cc491-contention-$test"
  args=(--city-graphics-candidate-049)
  case "$test" in
    domestic_commit_0494) profile="cc494-domestic-ci";;
    pending_save_reply_0494) profile="cc494-pending-ci";;
    legacy_visual_lifecycle_0494) args+=(--no-legacy-retire-0494);;
    nav_catalog_equivalence_0494) args+=(--full-day);;
  esac
  XDG_DATA_HOME="$dir/$profile/data" XDG_CONFIG_HOME="$dir/$profile/config" XDG_CACHE_HOME="$dir/$profile/cache" timeout 240 "$godot" --headless --path "$candidate/src" --script "$candidate/tests/$test.gd" -- "${args[@]}" > "$dir/$test.log" 2>&1 || { tail -80 "$dir/$test.log"; exit 5; }
  tail -10 "$dir/$test.log"
done
timeout 600 "$godot" --headless --path "$candidate/src" --export-release Android "$dest/unsigned.apk" > "$dir/export.log" 2>&1
if grep -E 'SCRIPT ERROR|Parse Error|Compilation failed' "$dir/export.log"; then exit 6; fi
python "$trusted/tools/release_ci/provider_manifest.py" "$dest/unsigned.apk"
python "$trusted/tools/release_ci/verify_apk.py" "$dest/unsigned.apk" "$version" "$code" --source-commit "$sha"
python "$trusted/tools/release_ci/extract_assets.py" "$dest/unsigned.apk" "$dir/new-assets"
XDG_DATA_HOME="$dir/packed-boot/data" XDG_CONFIG_HOME="$dir/packed-boot/config" XDG_CACHE_HOME="$dir/packed-boot/cache" timeout 180 "$godot" --headless --path "$dir/new-assets" --script "$trusted/tools/release_ci/boot_smoke.gd" > "$dir/boot.log" 2>&1 || { tail -60 "$dir/boot.log"; exit 7; }
tail -20 "$dir/boot.log"
python "$trusted/tools/release_ci/previous_release.py" "$trusted" "$dir/old.apk"
python "$trusted/tools/release_ci/extract_assets.py" "$dir/old.apk" "$dir/old-assets"
for spec in "old-assets seed" "new-assets check"; do
  read -r project arg <<<"$spec"
  XDG_DATA_HOME="$dir/compat/data" XDG_CONFIG_HOME="$dir/compat/config" XDG_CACHE_HOME="$dir/compat/cache" timeout 80 "$godot" --headless --path "$dir/$project" --script "$trusted/tools/release_ci/save_compat.gd" -- "$arg" > "$dir/save-$arg.log" 2>&1 || { tail -60 "$dir/save-$arg.log"; exit 8; }
  tail -10 "$dir/save-$arg.log"
done
echo "$req" > "$dest/request.json"
sha256sum "$dest/unsigned.apk"
