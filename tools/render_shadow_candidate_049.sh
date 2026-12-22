#!/bin/bash
# Reproducible cloud software-rendering harness. Requires an installed Xorg
# dummy driver, xauth, Godot and an imported project. Not an Android benchmark.
set -euo pipefail
cd "$(dirname "$0")/.."
P="$PWD"
SCRIPT="${1:?test script relative to repo, e.g. tests/capture_extended_furniture_049.gd}"
DEST="${2:?output directory relative to repo, e.g. .run/capture}"
RENDERER="${3:-gl_compatibility}"
DNUM="${CC049_DISPLAY:-84}"
[[ "$SCRIPT" == tests/*.gd && "$DEST" == .run/* && "$DEST" != *..* ]]
mkdir -p "$P/$DEST" "$P/$DEST/profile" "$P/.run/cache" "$P/.run/config"
A="$(mktemp "$P/.run/auth-XXXXXX")";chmod 600 "$A"
xauth -f "$A" add "127.0.0.1:$DNUM" . "$(openssl rand -hex 16)" >/dev/null
cp /etc/X11/xorg.conf "$P/.run/xorg-$DNUM.conf"
Xorg ":$DNUM" -config "$P/.run/xorg-$DNUM.conf" -logfile "$P/.run/xorg-$DNUM.log" -nolisten unix -nolisten local -listen tcp -auth "$A" -noreset -novtswitch -sharevts > "$P/.run/xorg-$DNUM.out" 2>&1 & xv=$!
trap 'kill "$xv" 2>/dev/null || true; rm -f "$A"' EXIT
sleep 3;kill -0 "$xv"
export DISPLAY="127.0.0.1:$DNUM" XAUTHORITY="$A" LIBGL_ALWAYS_SOFTWARE=1
export XDG_CACHE_HOME="$P/.run/cache" XDG_CONFIG_HOME="$P/.run/config"
export XDG_DATA_HOME="$P/$DEST/profile" CC049_CAPTURE="$P/$DEST"
args=(--original-street-049)
if [[ "${CC049_SKYLINE_LOD:-0}" == 1 ]]; then args+=(--original-skyline-lod-049);fi
if [[ "${CC049_CROWD_PACK:-0}" == 1 ]]; then args+=(--original-crowd-pack-049);fi
if [[ "${CC049_SKYLINE_BAKED:-0}" == 1 ]]; then args+=(--original-skyline-baked-049);fi
if [[ "${CC049_SHADOW_PACK:-0}" == 1 ]]; then args+=(--original-shadow-pack-049);fi
if [[ "${CC049_SHADOW_LOD_SAFE:-0}" == 1 ]]; then args+=(--original-shadow-lod-safe-049);fi
if [[ "${CC049_CLOSED_CULL:-0}" == 1 ]]; then args+=(--original-closed-cull-049);fi
if [[ "${CC049_CROWD_PREWARM:-0}" == 1 ]]; then args+=(--original-crowd-prewarm-049);fi
if [[ "${CC049_CROWD_ENTRY:-0}" == 1 ]]; then args+=(--original-crowd-entry-049);fi
if [[ "${CC049_LANDSCAPE_REFINE:-0}" == 1 ]]; then args+=(--original-landscape-refine-049);fi
if [[ "${CC049_OPTIMIZER_QUALITY_CACHE:-0}" == 1 ]]; then args+=(--optimizer-quality-cache-049);fi
timeout 300 godot --audio-driver Dummy --rendering-method "$RENDERER" --resolution 960x540 --path "$P/src" --script "$P/$SCRIPT" -- "${args[@]}" > "$P/$DEST/run.log" 2>&1
tail -20 "$P/$DEST/run.log"
