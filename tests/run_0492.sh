#!/usr/bin/env bash
# Exact-engine software tests. No owner save is used. Serial invocations
# intentionally avoid contention on 8GB development machines.
set -euo pipefail
engine="$(realpath "$1")"
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d /tmp/cc492-location-cc491-contention-cc484.XXXXXX)"
trap 'rm -rf "$work"' EXIT
export XDG_DATA_HOME="$work/import/data" XDG_CONFIG_HOME="$work/import/config" XDG_CACHE_HOME="$work/import/cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
"$engine" --version | grep '^4\.7\.2\.stable'
"$engine" --headless --editor --path "$root/src" --import > "$work/import.log" 2>&1
if grep -E 'SCRIPT ERROR|Parse Error|Compilation failed' "$work/import.log"; then exit 2; fi
for test in navigation_base_0492 nearest_exact_0492 npc_night_0492 npc_old_sleep_migration_0492 npc_night_visual_0492 npc_batched_count_0492 \
    location_commit_0492 location_commit_safety_0492 location_interior_0492 save_command_contention_0491 \
    viewport_disable_3d_0492 crowd_entry_viewport_0492 apartment_hidden_city_0491 original_crowd_entry_049 \
    vehicle_no_hidden_legacy_0492 original_bus_door_049 original_taxi_door_049 lighting_submission_0492 \
    monitor_graph_window_0492 frame_histogram_cost_0492 perf_core_0484 performance_metrics_0491 performance_reports_0484 performance_panel_0484 adaptive_gpu_0491 npc_animation_pacing_0491; do
  export XDG_DATA_HOME="$work/$test/data" XDG_CONFIG_HOME="$work/$test/config" XDG_CACHE_HOME="$work/$test/cache"
  mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
  echo "== $test =="
  timeout 240 "$engine" --headless --path "$root/src" --script "$root/tests/$test.gd" -- --city-graphics-candidate-049 > "$work/$test.log" 2>&1 || { cat "$work/$test.log"; exit 3; }
  if grep -E 'SCRIPT ERROR|Parse Error|^FAIL ' "$work/$test.log"; then exit 4; fi
  tail -3 "$work/$test.log"
done
