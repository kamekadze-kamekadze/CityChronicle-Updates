# Mobile Ultra follow-up — 0.4.9 (2026-12-22)
All tests run on the isolated cloud Godot 4.7.2 Vulkan Mobile/llvmpipe environment, without using the owner's PC or real save. Same night camera, 960×540, Ultra (4×MSAA, 100% scale, 4 lamps), uncapped diagnostic test only, 60 warmup frames. Main game process paused; this is software rendering, not phone or live gameplay performance. Run order reversed for the final terrain pair. 1% Low reported only for 120-frame sequences (mean worst ceil(n/100)); shorter rows are exploratory. Same conditions within each named series; do not combine or cherry-pick series.

## Decision: still blocked
- **Long control**: 0.4.8.6 mean 200.92 ms, current 0.4.9 mean 221.85 ms (FPS drop ≈9.43%, exceeding 5%). P95 230.41→251.40, P99 261.49→282.88 within +10%; 1% Low 3.73→3.52 is slightly below the −5% threshold. This supplies the previously missing ≥100-sample check.
- Centered 96m and 128m instance cells: 234.62/236.66 ms, despite fewer rendered primitives. More draw calls; both rejected. Implemented trial by assigning Mobile visual_chunk_size=96/128 and using half-cell offset for floor division; unchanged colliders/instances.
- Material palette: shared nearest palette textures for otherwise untextured opaque surfaces; draw calls 212 but mean 250.78 ms and merged bounds increased rendered primitives to 403566. One comparison showed larger pixel differences than the exact terrain split. Rejected. Patch retained, not applied.
- Exact 96m terrain chunks plus centered instance cells: initial 60-frame mean 207.91 vs paired 203.52 ms (within allowed 5% loss), P95/P99 improved. The longer reversed 120-frame confirmation **failed** average FPS: 206.62→224.13 ms (−7.81% FPS); 1% Low 3.37→3.51 improved, P95 259.08→252.18 improved, P99 278.07→283.05 within +10%. Rendered primitive count 260557 vs 368498 before; culling saves geometry, but that alone is not proof of time improvement. Retained as experimental patch, not production. Terrain-only variant with unpartitioned Mobile instance groups gave 235.21 ms in short exploratory run, rejected.
- Working branch retains verified Compatibility 48m optimization; Mobile/Forward+ production grouping unchanged. Do not release the stale signed code 78; no public APK/update.json changes. Physical Android performance remains unknown.

## Stronger exact geometry verification
Godot dummy headless MultiMesh getter can report identity transforms; the old headless entries hash is not sufficient evidence of per-instance color/transform equality. The updated fixture now reports null for the instance hash in headless and distinguishes real render-backed readback. Repeated **actual Compatibility/OpenGL** fixture against current production source: 624 instances, 623 nonzero transforms, before/after hash **2f36411e85a43b63d3cae6cf5c747abe9a05778f332dae36d37225200acc6b79**, 324 ordered navigation areas unchanged **1620eb5e2430c8854649ab94475b65878809040674b35eaf19f95f15238ef5ee**, visual nodes 4→10, garden/house groups 1 each. This confirms the prior preservation claim with the proper backend.
Actual Mobile/Vulkan fixture for experimental centered 96m: 624 instances, before/after hash **01c93a7e22fc1a560c4cb9b463a32fab3a61c7e14246f23012a3f5f67c9b5280**, navigation SHA **cc7a6199b0cd4a35dd2e8234dc7409b858681496c3c6dad6abc96a0ebbc8a6f1**, visual nodes 4→20. Terrain fixture (actual Mobile): 722 oriented triangles, 25 patches, exact position/color/winding and bounds, normal delta max 0.00003735, tangent delta max 0.00006763 (GPU encoding precision). Test patch preserves globally computed normals, tangents and colors and falls back on unhandled mesh attributes. This proves exact data preservation, not performance or physical appearance.
The test for terrain partition is under tools/experiments; run it after applying the rejected terrain96 patch, not on production.

## Raw results
[Frame series](evidence/mobile_ultra_049_followup.json) (synthetic only). No owner report or user-private data included.

| Run | Frames | Mean ms | Software FPS | 1% Low | P95 ms | P99 ms | Median draws | Mean primitives |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline-mobile-ultra-night-large | 120 | 200.92 | 4.98 | 3.73 | 230.41 | 261.49 | 204 | 368498 |
| baseline-mobile-ultra-night-next | 60 | 203.52 | 4.91 | n/a | 252.29 | 310.07 | 204 | 368498 |
| baseline-mobile-ultra-night-terraincheck | 120 | 206.62 | 4.84 | 3.37 | 259.08 | 278.07 | 204 | 368498 |
| candidate-mobile-ultra-night-large | 120 | 221.85 | 4.51 | 3.52 | 251.40 | 282.88 | 225 | 385163 |
| candidate-mobile-ultra-night-next | 60 | 239.51 | 4.18 | n/a | 267.71 | 299.43 | 225 | 385163 |
| cell128-mobile-ultra-night-large | 120 | 236.66 | 4.23 | 3.26 | 274.69 | 297.97 | 234 | 301643 |
| cell96-mobile-ultra-night-large | 120 | 234.62 | 4.26 | 3.11 | 278.13 | 314.00 | 234 | 276083 |
| palette-mobile-ultra-night-next | 60 | 250.78 | 3.99 | n/a | 273.62 | 322.04 | 212 | 403566 |
| terrain96-mobile-ultra-night-next | 60 | 207.91 | 4.81 | n/a | 246.47 | 265.14 | 238 | 260557 |
| terrain96-mobile-ultra-night-terraincheck | 120 | 224.13 | 4.46 | 3.51 | 252.18 | 283.05 | 238 | 260557 |
| terrainonly-mobile-ultra-night-terrainonly | 60 | 235.21 | 4.25 | n/a | 270.88 | 302.45 | 232 | 371941 |
