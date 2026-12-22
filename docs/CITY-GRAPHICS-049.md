# City Graphics Revolution — 0.4.9 development candidate
Base: public 0.4.8.6 / 77, main 94f97dc. Physical acceptance from owner: 10/10 required report checks; Share did not work and is no longer required.
## Transfer compatibility
| resource | main world decision | reason |
|---|---|---|
| Lab 0.4.8.3 residential building | cropped upper shell, decimated, fits original silhouette above 3.10m | retain ground floor layout/door/address/cutaway and original navigation |
| Taxi & bus | static external body decimated, source-aligned wheels, opaque glass | main world traffic roots and stop logic differ from lab vehicles; preserve existing movement/envelope; main game doesn't render a boarded cabin |
| Lab vegetation | derivative branching/leaf geometry, four materials, cell batches | avoid hero 7.5k triangle trees in whole city; no new navigation obstacles |
| Lab furniture | individually authored bed, sofa; original footprints/rotation/paint | no wholesale apartment replacement; original furniture IDs/actions remain |
| Lab person | not safely interchangeable | different bone names/rest transforms; current model has age, identity, clothing, actions, animated rig; one adult lab mesh cannot replace all 176 |
| Lab maps | shared albedo/normal/roughness, UV for imported models | only supported StandardMaterial3D features; Compatibility remains default |
| Lab street and full cafe/apartment shells | not substituted wholesale | offsets/doors/walkability, existing furniture and ownership differ |
## No change to game rules
All old route AABBs are indexed before presentation replacement. Old traffic roots and scale remain. No changes to host, economy, wardrobe IDs, save schema, network, lab app or signed update mechanism. All 176 residents remain.
## Export
Removed Share from both main/lab diagnostic panel; retained HTML generation/open/save/history. Android 10+ verified by owner in 0.4.8.6. Android 7–9 public Downloads unsupported; no misleading instruction to use deleted button.
## Readiness
First Mesa llvmpipe comparison revealed severe regression: square frame time 130.87→229.61ms (8 samples, fixed camera; not live Android). Independent review found wheel fit, taxi alpha, night windows, seat anchors, large tree batches and material ownership problems. Corrected wheel coordinates in source model space; opaque main-world glazing; adjusted bed/sofa mesh heights; registered lightglass; split tree clusters; private furniture materials; reduced geometry. Further regression and actual Android performance remain gates.

## Additional measured gate: not ready
After introducing authored UV instead of triplanar on imported material surfaces, matched 18-frame average frame times improved: overview 163.52 → 146.83 ms, square 143.16 → 140.41 ms, residential 144.60 → 132.41 ms. The longer 60-frame night repeat still regressed: 75.94 → 87.58 ms (+15.3%), P95 87.38 → 98.91 ms (+13.2%). This exceeds the requested software gate. A further geometry-batching trial reduced night draw calls from 300 to 288 but had 96.58 ms mean / 120.79 ms P95, and introduced white foliage in real render frames, so it was reverted. These are Mesa software measurements, not Android.
Signed internal APK at source a752c15 (same src tree after reverting trial): 93,150,189 bytes SHA-256 878a2b2911982087ce1fcedc87dcf311ddce615c60cf497dfa892b0b2b4abdaf, certificate matched official 0.4.8.6, v2/v3 and zipalign -P 16 passed. No release or update.json changes, because performance and artistic scope are not ready. The Godot SDK export warns about themed icon and optional Vulkan manifest attributes (same AXML values on previous official APK); physical installation not tested.

A separate night-emission batching attempt was independently reviewed and dropped draw calls to 284, but the 60-frame software run was 101.15 ms mean / 119.46 ms P95, so it was also reverted. The signed candidate is preserved and exact source tree restored. Public release gate remains closed until the art migration and comparable performance issues are resolved.

Final anchor regression: actual camera-independent character action test initially flagged the sofa because both arms shared one combined bounding box across the sitting area. The mesh groups were split into left/right arms and pillows while preserving the cushion at 0.759 m. The original unmodified interior character test then passed, along with construction-cycle and network-economy tests on isolated profiles. This does not close the measured night performance blocker.

Final signed candidate after seating-group fix: code 78, package org.citychronicle.firstday, Android ARM64, 93,146,093 bytes; SHA-256 f8461908eaa6193610edda4bd4aba67a3e6cd1dacd60c74c64982a5b053fdfbc. Certificate matched official 0.4.8.6; v2/v3, 16 KiB alignment and tools/apk_audit.py all passed. Source tree 5145b9775816bff0722fe62f97b2f1940c97821a. No public release or signed manifest published; do not install code 78 into the only production save while night regression remains.

## Follow-up: actual Android 0.4.8.6 diagnostic session
Owner supplied the universal HTML after the candidate. Extracted embedded retained JSON: 662.39s active, 38,291 frames, 34,895 main-play frames, background 2503.52s excluded; main play mean 58.54 FPS, 1% low 20.62, P95 21.63 ms, P99 32.63 ms; streets 413.16s, mean 58.79 FPS, 1% low 19.69. Renderer Mobile Vulkan, main profile Ultra, 1440×648, cap 60. This is baseline 0.4.8.6 only, not a measured before/after on Android. No clock field existed, so time-of-day attribution is not possible. The last 132 of 497 events were retained (128 completed windows / 4 pending, 365 older windows rotated); of the 16 retained events with peak ≥50 ms, 12 were classified probable NPC navigation and 4 save. Actual CPU scopes show NPC AI 47.51 ms mean across 96 calls, maximum 123.38 ms, autosave snapshot 30.03 ms mean across 120 calls, maximum 43.51 ms. Nested scopes must not be added; no causal claim for events whose details rotated. No thermal value exposed, no demonstrated memory leak.
- Added revision-scoped bounded cache of scalar route-duration estimates separate from 768 geometry routes. Max 4096 entries; unavailable routes invalidate on grid change. No route geometry, resident schedule, save or network protocol changes. Two serial headless 384-tick simulations, 176 residents, same exact state SHA-256 in all four runs. Measured total 7045→6197 ms and 7274→6477 ms; AI P95 33.01→30.34 ms and 34.08→30.48 ms. Forced-geometry-eviction test is synthetic, not physical FPS.
- Added sampled game minute of day and lighting factor to main and lab HTML. Mixed lighting aggregates are marked unavailable, not attributed to the wrong time. Added up to 2048 compact event summaries so early causes survive the 128 full-window rotation. Full window count invariants unchanged; timed slice rebase and lower bound when compact cap is exceeded. Test 497 synthetic events: all 497 IDs retained (128 detailed, 369 compact); independent review corrections checked. Historical payloads still read.
- Core tests: navigation, blocked-route recovery, 3 nights 176 residents, NPC alternatives, scalar cache invalidation, timed/archive HTML, old report regression, actual integrated report workflow all PASS. This does not solve 0.4.9 nighttime rendering gate or avoid heavy snapshot copy; no physical performance gain claimed. Public main and updater stay on 0.4.8.6 until readiness.

## Night investigation (structural probe, not rendered frame timing)
Added `tests/night_scene_stats_049.gd` and extended `tests/capture_city_049.gd` for a reproducible isolated camera, Medium/Ultra presets, adjustable warm-up and sample counts, optional uncapped benchmark (explicit settings are recorded), and a single selected scenario. Original defaults remain intact. No production scene, graphics profile or save system was changed.

Godot 4.7.2 headless, same fresh synthetic world, 176 NPC, same fixed camera (10,9,13) toward (0,1,0), FOV 46°, viewport 960×540, day 720 and night 1320. Both source checkouts loaded successfully; settings for each respective preset exactly matched. Conservative AABB/frustum counts include entire intersecting MultiMesh batches, don't implement renderer occlusion/visibility ranges, and do not measure draw calls, illuminated pixels, FPS or GPU time. They are upper-bound structural indicators.

| Night structural count | 0.4.8.6 | 0.4.9 |
|---|---:|---:|
| Potential geometry nodes | 163 | 187 |
| Potential mesh surfaces | 243 | 271 |
| Potential triangles (including instancing) | 338830 | 383348 |
| Potential shadow-casting triangles | 94512 | 104366 |
| Medium lamps | 2 | 2 |
| Medium overlapping mesh-surface/light pairs | 34 | 40 |
| Medium overlapping triangle/light pairs | 49864 | 56576 |
| Ultra lamps | 4 | 4 |
| Ultra overlapping mesh-surface/light pairs | 71 | 103 |
| Ultra overlapping triangle/light pairs | 98252 | 134780 |

These establish additional geometric/light-intersection work in equal presets, not the exact cause of a frame regression. In Medium the new bus contributes six surface/light pairs, while Ultra's new house, taxi and bus contribute 38 combined. All configured active point lamps have shadows disabled in both versions. Investigate grouping/surface costs and illumination in a rendered test, not by blindly removing lights. Day/night share the same geometry in this fixed scene.

Current cloud executor has no physical GPU and denied creation of a local Unix display socket even for an isolated Xvfb test; Godot Mobile Vulkan could not initialize a display, so no new FPS measurements or screenshots were produced. The attached Windows machine had only about 1.1 GiB free RAM at the check, insufficient for safely loading both heavy test builds without disturbing the owner; no game was started on it. Night performance remains an open release gate. No APK or updater has been changed on public main.

Reproduction: use freshly isolated profile directories for both checkouts, run the same script from the candidate against each project, on the same renderer/device. For structural only, set `XDG_DATA_HOME` to a new path containing `cc049-structural`, `CC049_STRUCTURAL` to an absolute JSON filename, then use Godot `--headless --path <project>/src --script <candidate>/tests/night_scene_stats_049.gd`. For actual frame-time measurement use a real graphics display, `CC049_CAPTURE` unique absolute directory, `CC049_CASE=night`, `CC049_PROFILE=medium` or `ultra`, `CC049_WARMUP=120`, `CC049_SAMPLES=240`, `CC049_UNCAPPED=1`, `--resolution 960x540 --rendering-method mobile` (also repeat Compatibility). Keep both shader/cache states and test order comparable; repeat reversed order. In headless the capture script correctly refuses to produce images.

## Cloud-rendered night verification
See [NIGHT-CLOUD-049.md](NIGHT-CLOUD-049.md) for measured frame samples and renderer-specific static landscape optimization. Compatibility fixed-camera gate passed; Mobile Ultra comparison remains blocked. Public 0.4.8.6 unchanged.
