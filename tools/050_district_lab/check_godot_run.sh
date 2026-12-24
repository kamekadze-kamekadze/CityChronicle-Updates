#!/usr/bin/env bash
# Godot can return zero after a script error emitted during idle shutdown.
# Require positive evidence and inspect the entire log after the process exits.
set -euo pipefail
log="${1:?log}"; marker="${2:?success ERE}"; shift 2
if "$@" >"$log" 2>&1; then :
else status=$?; tail -80 "$log"; exit "$status"; fi
if grep -nE '^ERROR:|SCRIPT ERROR|Parse Error|Compilation failed' "$log"; then
  echo "Godot reported a script failure" >&2; exit 1
fi
grep -qE -- "$marker" "$log" || { echo "No positive success marker: $marker" >&2;tail -80 "$log";exit 1; }
tail -5 "$log"
