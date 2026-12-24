# District050 render-only replay

Capture the **real**, isolated `stream` district (source commit
`3b5d9c4846e669707ceda636c38cb2a28fdb6f9e`) in pinned official Godot 4.7.2 on Linux.
No player save, release signing, public manifest, engine installation or benchmark is involved.
The recorder and replay driver live outside `src/`. See the repository's
`ASSET_LICENSES.md` for source asset attribution. No dependency apart from the
original project, Godot (MIT), Python 3.11+ standard library, git and bash.

```sh
GODOT_BIN=/path/to/Godot_v4.7.2-stable_linux.x86_64 \
  bash tools/unity_lab/capture/run.sh /absolute/path/new-private-output --geometry
```

Omit `--geometry` for pose data + native replay alone. The optional mode requires
the companion `../assets/export_object.gd`. Outputs can be large. A clean run
archives the exact source commit into temporary staging, applies only the existing
lab staging settings, imports the original asset set and uses its isolated Linux
district entry. No repository source, public APK, or game data is modified.
The original 100-person simulation, async stream preparation, dressed citizen rigs,
DistrictPlay camera, normal first entrance and transit controller all run in the
recorder. No teleport, target population injection, fake crowd, or CSV camera fit.
A bounded **three-second** fixed-tick input warmup occurs at the real spawn (center
of the district; not a cold app start). This is a newly captured control path, not
an extraction of precise camera poses from an old device report. Async IO may
finish on different ticks between separate captures: freeze one capture and use
that **same hash** in both engines; do not generate each engine's path independently.

## File and timing contracts

* `replay.json.gz`: UTF-8 gzip JSON with `{header,rigs,frames}`. For incremental
  loading the byte-equivalent component inputs are also written as `header.json`,
  `rigs.json`, and `frames.jsonl` (one frame per line). Gzip has a fixed mtime.
* Output is **60 fixed ticks per second**, not source frame times. `tick` is the
  native route input tick; `t=tick/60` seconds. Observe after `_physics_process`,
  district presentation and resident pose updates, before drawing. The Linux
  headless renderer builds true meshes/rigs but produces no GPU timing or screenshot.
* `first_cafe`: last 18 available threshold approach ticks and first 66 ticks
  inside the first café. `bus_approach`: last 18 near-stop ticks through boarding,
  then 144 ticks aboard (bus dwells). `bus_arrival`: 60 consecutive ticks of
  actual travel towards the park stop. `day_park`: first 120 ticks in the day park.
  Four deliberately short micro-windows, with explicit cuts between segments.
  No smoothing, speed changes, interpolation across cuts, or claimed 20-minute parity.
* Matrices are **row-major**, translations at 3,7,11. Data already uses the
  glTFast convention: C=diag(-1,1,1), meters, reflected X. Generic world and
  local matrices use C*M*C; forward-facing cameras and lights are separately built
  using forward=C*(-GodotZ) and up=C*GodotY. In Unity set the supplied matrix as
  is. Never reflect an already-converted pose a second time. Native, unconverted
  `projectionGodot` is diagnostic; do not use it as a GPU backend-specific clip matrix.
  The camera includes FOV, near/far, keepAspect, cull mask and an asymmetric
  world-space probe + its native top-left pixel for an independent projection check.
* `actors` includes every actual visible-in-tree professional model, not just actors
  inside the camera. A player is absent while its avatar is hidden; `inFrustum`
  matches native root +1 m test (not pixel occlusion). `sourceVisibleNPC` stores
  the native presentation counter separately from snapshot-derived `visibleNPC`.
  Shared rig arrays provide bone names, parent indices and local rest matrices.
  Every actor includes its own root, skeleton world, **all local bone poses**
  (flat N*16 floats), exact source resource, appearance, lod, motion label and
  clip time. During a newly spawned rest pose `clipActive=false` legitimately
  means no clip is assigned; authoritative bone transforms are still mandatory.
* `vehicles` includes the real bus/taxi body transforms plus exact local
  wheel/door/steering poses, indicators/brake emission and source ordinal paths.
  `cells` covers all 30 cells including unloaded, full and outline, active and
  built tier, per-cell visibility, café-shell overrides and per-horizon-part masks.
  Stable binding keys are `npc:NNN:lodN`, `player`, `bus`, `taxi`,
  `cell:x:z:lodN`, `cafe`, `horizon`. No placeholder is allowed.
  `environment`, `sun`, `lights` and explicit first-room visibility capture the
  day sky, native sun/shadows and active local lights including café fixtures.

## What passes, what does not

`pack_trace.py` refuses truncated or discontinuous clips, missing/nonmoving bus,
wrong density, missing cell/rig binding, missing first-café lights or invalid matrix
dimensions/projection. It prints the new private trace hash, frame counts, native
bone samples, demographics-free density ranges and numeric projection residual.
`playback.gd` disables the live simulation/inputs and restores the *native* scene
using its original geometry/material/character factories and the recorded poses.
It checks every applied local bone, frustum membership and projection residual.
The Linux driver reads JSON per tick for **functional verification**, not performance
scoring. A shipment-quality Android comparison needs predecoded pose buffers and
identical presentation timing in both engines, output-resolution verification,
native Vulkan/4x MSAA, screenshot/motion approval and on-device cold/warm alternation.
Shader TIME, sky/shader conversions, GPU occlusion and shadow-map rasterization
are **not** proven equal by pose replay.

### Prebound renderer control

`prebound.gd` is the second native runner. It prebuilds the same exact
actor/LOD/cell/vehicle bindings the Unity driver holds, prepares the first
café, decodes the whole trace into native transforms, resolves all moving
parts up front and freezes the live Host. Each pose applies visibility masks,
camera, sky, real light parameters, vehicle articulation and every recorded
bone, including off-frustum displayed actors. Its **functional** default checks
bone transforms, landmark projection, frustum membership and an invariant scene
node count on every pose. Preparation time is separate and system-dependent.
Separate engine-neutral captures may differ because disk IO during production
streaming is asynchronous.

Opt-in `--native-app-intervals` (passed after Godot's `--`) runs a distinct
warm, prebound cadence mode under a real Mobile Vulkan display. It refuses the
headless verifier and fixed-step arguments. Internal render size comes from the
original compositor probe before/after the windows; 4× MSAA is checked in requested
viewport settings (not an independent GPU texture sample-count readback). Cap 60.
This path applies the first pose for 30 warmup frames, then runs at least 3 complete
passes without skipping any measured interval. Add `--native-20min` for a minimum
of 1,200 wall seconds ending at a full pass. Application-to-application intervals
are not hardware display-present events. Shader warmness, thermals, Android
acceptance and actual physical MSAA samples remain separate gates. Screenshots
of each distinct segment/phase/room state use full-size readbacks *after*
measurement. Headless execution neither verifies these images nor accepts
the hardware path. No Android player is packaged by these scripts.
