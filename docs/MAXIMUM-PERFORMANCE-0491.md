# 0.4.9.1 Maximum Performance Revolution — engineering checkpoint

Baseline public main c71515229f8f28342290445e0ed40fd2008c5cce (0.4.9/code 78). Physical owner HTML 161.98 s; 2477 gameplay frames, 23.7046 FPS, 1% low 9.5403, P95 54.35775 ms, P99 60.564 ms. 204 gameplay telemetry samples: median GPU 42.7855 ms, CPU render 3.3835 ms, physics 0.576 ms, 595 draw calls, 733890 primitives, NPC visible 2 median, max 10. Park Озёрный 47 s, 20.80 FPS, P95 55.36 ms. Skyline/audit control scene and these physical samples are distinct. 37 instability events. Concurrent save command waited 169.104 ms; maximum startup gap 9358 ms. PSS peak 960418816 bytes (915.93 MiB). GPU bottleneck supported by measured timings, not all remaining causes established.

Graphify matched exact baseline commit: 6762 nodes, 13834 edges, 522 communities. Relevant runtime dependency flow: startup_0485 → main → original_street/original_landscape/skyline, boulevard/crowd → professional_character/character_visual; main → host → npc_routes + world_save/autosave_worker; main/flat_view → PerformanceMonitor → report service/export. GameOptimizer 0.5.3 audit executed; baseline 923 files, 135 scripts, 70 textures, heuristic score 0/100 (not a performance benchmark). No automatic quality governor from plugin installed.

## Confirmed isolated improvements
- NPC public snapshot route equivalence across 32 views and 176 NPC; scoped cache avoids repeated route samples; paired P95 23.895→14.395 ms under software test, other paired run 77.726→52.828 ms under contention. Remote LOD2 visual poses 30 Hz with exact accumulated animation time; near/action/talk full-rate. 17 original shoe LOD index buffers restored byte-identical.
- Save congestion: command remains pending with same seq and no mutation while older periodic writer active, then retries and commits once. Deterministic injected contention 748.555 ms→0.411 ms response, not final durable write time. Existing async/atomic backup and recovery preserved; sync transaction cost still requires further optimization.
- Staged startup: 12 resource requests with zero errors, 65 towers restored. Headless first test 25.673→14.876 s and longest gap 6.845→3.449 s; separate staged run longest gap 2.762 s with CPU contention (not directly comparable absolute duration).
- Native packed array vehicle bake: four model builds 1508.101→431.777 ms sequential software run; vertex/normal/index SHA matches exactly.
- Window light materials cached: 24 unique refs; 6 presets × 6 night values equal. 1200 updates old→new 968.982→165.230 ms, 1050.864→41.641 ms, 544.391→34.266 ms headless; no GPU claim.
- Landscape precomputations and verified hidden legacy 85 batches/3832 instances retired, 1574 forest + 58 trail + 6 garden trees, nav revision 4484, 176 NPC preserved. Transform/AABB SHA unchanged.
- Adaptive resolution only explicit opt-in, now GPU/CPU timing-aware, thermal/memory recovery guard + telemetry. Fixed Ultra unchanged. Unit test PASS.

## Release gate
No public 0.4.9.1 until integrated regression, real frames and review, exact Godot 4.7.2 Android ARM64 and original signing, public GitHub Release asset, new signed update-v2.json. Legacy root APK + update.json remain bridge code 78. User report contains personal session metadata; only aggregate engineering values are committed. Android physical performance not established on developer environment.
