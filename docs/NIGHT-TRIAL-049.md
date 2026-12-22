# Night graphics: combined optimisation trial (22 December 2026)
**Not a release.** The verified atmosphere guard is integrated on the working branch. The combined light-signature + planar UV change is a guarded experimental patch, not applied to the public game. The public updater remains 0.4.8.6/77.
## Reproducibility
Godot 4.7.2, Mesa llvmpipe cloud, same 960×540 viewport, camera (10,9,13) toward (0,1,0), fixed synthetic seed/owner, night minute 1320, Ultra with unmodified profile, panel hidden, monitor active, game process paused, call landscape.update on each frame. 60 warmups and 120 frames. No owner device or real save. Render timings are the software adapter. These are short series; 1% Low uses two slowest frames, P95 and P99 nearest rank; not robust for release. Separate per-profile smoke uses 12 warmups and 18 captures per time, not comparable to this run. No extrapolation to Android.
## Results
| Metric | Public 0.4.8.6 | Combined 0.4.9 trial |
|---|---:|---:|
| mean frame ms | 273.96 | 239.78 |
| FPS | 3.65 | 4.17 |
| 1% Low FPS (exploratory) | 2.76 | 3.18 |
| P95 ms | 325.82 | 282.42 |
| P99 ms | 350.35 | 313.24 |
| render CPU ms | 1.003 | 1.102 |
| Render GPU ms (software adapter) | 264.47 | 230.14 |
| Draws, visible pass | 228 | 249 |
| Primitives, visible pass | 442058 | 458723 |
| PSS KiB (cloud process) | 1985214 | 2793098 |
| RSS KiB (cloud process) | 1995532 | 2803416 |
| Engine GPU accounting bytes | 238273648 | 250774944 |

Time improves 12.48% relative to baseline in this ONE controlled pair; all frame-time thresholds pass in this pair. Cloud PSS increases 40.7%; this is NOT Android PSS. Engine GPU accounting increases 5.25%; it is not additive to PSS. The PSS gate is not cleared; repeated same-condition measurements and allocation analysis needed. Software pipeline caches, extra art resources and transient memory are plausible contributors, not established attribution. A prior 120-frame frozen series failed the Mobile average-FPS gate; do not combine measurements across harness conditions.
## Independent individual experiments
- Atmosphere: 275.51→235.02 ms; exact setter equivalence; guard integrated.
- Conservative per-light signature for several large fixed landscape batches, only Mobile: 267.13→249.38 ms (60 measured/36 warmed, no sky replay); no change in visible draws (249) / primitives (458723). Static same screenshot whole-image exact pixels 99.9915%, RGB MAE 0.000873 of 255, SSIM 0.999981, max difference 37. Conservative sphere/AABB with 5cm margin; light masks preserve all other lights and layer-1 dynamic actors. Exterior only. Not proven in all scenes yet.
- Seven direct static axis-aligned box mesh planar UV trial: 236.34→231.11 ms (60 frames, separate trial); normal maps and albedo retained, but quantised normals not perfectly exact and cloud PSS grew 8.7% vs candidate. Combined deterministic screenshot relative to signature-control candidate: exact 99.7641%, mean abs RGB delta 0.003/255, SSIM 0.999942; dynamic state and raster rounding may contribute. Direct close-view parity still needs verification; retain as trial.
- The patch is available under tools/experiments/lighting_signature_planar_049.patch. Apply to the atmosphere-guard branch in an isolated worktree; the test fixtures accompany the patch. The diagnostic toggles were restored; none are shipped.
## Outstanding gates
Repeated matched runs, render/memory attribution and Android PSS; day/other profiles and live transitions; professional character migration (rig incompatibility, current animated residents retained); fresh signed APK/release verification. No public tag, update.json change or stale APK publication.

## Six profile matrix
All six profiles on GL Compatibility and Mobile Vulkan, daylight minute 720 and night minute 1320: 24 rendered scenarios, 18 samples each (432 measured frames), 12 warmup frames each, actual PNG screenshots. All 24 capture cases completed with no error reported by Godot; runner exit 127 followed completion because its on-disk shell file was edited during execution (not a rendering failure). This is a smoke matrix of the combined experimental variant, not a performance acceptance suite, and no before/after close-up parity is implied. Raw arrays: [render_profile_matrix_049.json](evidence/render_profile_matrix_049.json).

## Live route smoke (combined trial, Mobile Medium)
All nine phases completed, LIVE_ROUTE_DONE errors=[]. Actual simulation processing enabled, synthetic host commands, 176 residents throughout, no user save. Walk target remained in square; this is not a verified long street route. Café, market, rent apartment, porch, re-enter apartment, return to porch, autosave completed. No physical Android, no valid baseline comparison yet.

| Phase | Location | Frames | Mean ms | PSS MiB | Autosaves completed |
|---|---|---:|---:|---:|---:|
| apartment | home | 48 | 230.73 | 2205.95 | 6 |
| autosave | porch | 36 | 125.74 | 2245.48 | 11 |
| cafe | cafe | 36 | 145.91 | 2082.82 | 3 |
| exit_again | porch | 36 | 132.71 | 2245.43 | 9 |
| exit_apartment | porch | 36 | 137.15 | 2205.93 | 7 |
| reenter_apartment | home | 36 | 185.54 | 2249.55 | 8 |
| shop | market | 68 | 163.88 | 2089.22 | 5 |
| square | square | 36 | 152.03 | 2081.27 | 1 |
| walk_street | square | 36 | 138.12 | 2082.61 | 2 |

Raw arrays: [live_route_combined_049.json](evidence/live_route_combined_049.json). No claim of absence of leaks; short run and no matched old-version route yet.
