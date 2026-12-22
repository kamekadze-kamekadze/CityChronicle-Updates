# 0.4.9 — cloud night validation (2026-12-22)
No load was placed on the owner's PC. An authenticated private TCP X virtual framebuffer allowed both Godot 4.7.2 Compatibility/OpenGL and Forward Mobile/Vulkan on Mesa llvmpipe, with real rendered screenshots. No physical Android test is implied. The first long Mobile Ultra attempt timed out at 240s; later instrumented trials disabled the render loop during synthetic boot, re-enabled it before warm-up, and captured real scenes. Same device, fixed camera and 960×540, night minute 1320; original Medium/Ultra presets, uncapped test-only FPS, requested VSync disabled. Main process paused; some independent visual/diagnostic processes still run. Results compare only within like-named series, not cross-series averages; short rows have inadequate sample count for stable 1% low. P95/P99 nearest rank; FPS=1000/mean frame time; 1% low=1000/mean slowest ceil(n/100) only for n>=100. These are renderer-only tests, not live gameplay FPS. Android PSS and thermals unmeasured.

## Findings and actual implementation
- Original Compatibility Medium 0.4.8.6 vs 0.4.9: mean 62.35→74.29 ms, P95 85.53→93.90, P99 91.95→146.82. Refused public release.
- Material-only trial (same-material batching + closed-mesh backface culling + merge equal house materials) improved vs unoptimized branch in two reversals but failed longer matched Compatibility test 60.09→73.75 ms. Rejected patch preserved as a reproduction artifact, not in production source.
- Global landscape MultiMeshes previously grouped nearly the entire map by material key; split static visual instances into 32m/48m cells while retaining transforms/colors and authoritative navigation indexing order. 32m night reduced rendered primitives ~373145→235434, with 99.684% exact pixels in one comparison; dynamic NPC and monitor can differ. 48m reduced to 251670, with fewer draws than 32m. On software Mobile Ultra both 32m/48m failed at least one regression threshold; do not use these on that renderer.
- Implemented hybrid in working source: exact 48m spatial batches only for Compatibility, original whole batches for Mobile/Forward+. Whole houses and garden visibility groups remain unchanged; no culling change to navigation, gameplay or save state.
- Hybrid Compatibility matched pair: baseline 67.43→64.77 ms, 1% Low 7.49→7.70 FPS, P95 92.61→91.50 ms, P99 120.51→128.96 ms (+7.0%, within 10%); draws 272→314, primitives 354177→251670. This clears the available fixed-camera comparison, not physical Android performance.
- Hybrid Mobile Ultra matched pair: 200.10→229.72 ms, P95 215.15→251.45 ms, P99 215.83→261.07 ms. This exceeds the requested gates (1% low insufficient with 36 frames). Original warmed Mobile Medium candidate 82.39→79.83 ms, but that does not clear the Ultra regression.
- Mobile remains blocked. No APK or public manifest changed. The professional character migration still requires rig/animation compatibility; don't imply it was completed. Do not publish the previously signed code 78 because source has changed and gates remain open.

## Regression tests
- Fixture: 624 instances, exact transform/color multiset SHA-256 **38f3a6d2f82cd756037574b406d068186a581b837524e117f4a8df971f9a77af** before/after; identical ordered 324 navigation/inspection AABBs SHA-256 **1620eb5e2430c8854649ab94475b65878809040674b35eaf19f95f15238ef5ee**. Garden and house groups remain 1 each, visual nodes 4→10.
- Actual Godot city-art checks before/after: navigation revision 3921 and 176 NPC unchanged, PASS. Both headless runs emitted the same five dummy material errors. No new GDScript failures. Actual threaded startup PASS (existing exit leak warning), authoritative navigation PASS, interior character actions PASS, official 0.4.8.6 seeded synthetic save loaded in hybrid with cash/property/furniture/176 NPC intact, actual report workflow PASS. Android physical and GPU instrumentation remain open.

## Matched frame-time samples
Raw synthetic measurements in [night_049_cloud.json](evidence/night_049_cloud.json). No owner report or personal information included. Each row represents a distinct run; comparisons across different series are invalid.
| Run | Frames | Mean ms | FPS | 1% low | P95 ms | P99 ms | Median draw calls | Mean primitives |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline-gl_compatibility-medium-night-a | 90 | 62.35 | 16.04 | n/a | 85.53 | 91.95 | 272 | 354177 |
| baseline-gl_compatibility-medium-night-fast | 60 | 67.51 | 14.81 | n/a | 80.94 | 124.01 | 272 | 354179 |
| baseline-gl_compatibility-medium-night-fast2 | 90 | 73.18 | 13.67 | n/a | 134.76 | 174.75 | 272 | 354178 |
| baseline-gl_compatibility-medium-night-hybrid | 120 | 67.43 | 14.83 | 7.49 | 92.61 | 120.51 | 272 | 354178 |
| baseline-gl_compatibility-medium-night-long | 180 | 60.09 | 16.64 | 10.29 | 79.13 | 96.77 | 272 | 354176 |
| baseline-gl_compatibility-medium-night-partition | 120 | 76.21 | 13.12 | 5.83 | 113.89 | 159.65 | 272 | 354177 |
| baseline-gl_compatibility-medium-night-refine | 90 | 67.72 | 14.77 | n/a | 99.68 | 129.51 | 272 | 354178 |
| baseline-mobile-medium-night-short | 18 | 409.67 | 2.44 | n/a | 1312.45 | 1312.45 | 197 | 354174 |
| baseline-mobile-medium-night-warm | 60 | 82.39 | 12.14 | n/a | 97.47 | 128.50 | 197 | 354176 |
| baseline-mobile-ultra-night-hybrid | 36 | 200.10 | 5.00 | n/a | 215.15 | 215.83 | 204 | 368498 |
| baseline-mobile-ultra-night-refine | 36 | 205.22 | 4.87 | n/a | 225.73 | 252.43 | 204 | 368498 |
| baseline-mobile-ultra-night-ultra | 36 | 225.65 | 4.43 | n/a | 269.84 | 270.77 | 204 | 368498 |
| candidate-gl_compatibility-medium-night-a | 90 | 74.29 | 13.46 | n/a | 93.90 | 146.82 | 300 | 373145 |
| candidate-gl_compatibility-medium-night-fast | 60 | 91.32 | 10.95 | n/a | 134.39 | 164.03 | 297 | 370843 |
| candidate-gl_compatibility-medium-night-fast2 | 90 | 78.88 | 12.68 | n/a | 132.14 | 162.49 | 297 | 370843 |
| candidate-mobile-medium-night-short | 18 | 325.01 | 3.08 | n/a | 1124.71 | 1124.71 | 221 | 373143 |
| candidate-mobile-medium-night-warm | 60 | 79.83 | 12.53 | n/a | 93.07 | 97.37 | 221 | 373145 |
| hybrid-gl_compatibility-medium-night-hybrid | 120 | 64.77 | 15.44 | 7.70 | 91.50 | 128.96 | 314 | 251670 |
| hybrid-mobile-ultra-night-hybrid | 36 | 229.72 | 4.35 | n/a | 251.45 | 261.07 | 228 | 387467 |
| partition-gl_compatibility-medium-night-partition | 120 | 64.70 | 15.46 | 8.28 | 81.33 | 120.76 | 327 | 235434 |
| partition-mobile-ultra-night-partition | 36 | 238.81 | 4.19 | n/a | 262.99 | 287.09 | 258 | 252059 |
| partition48-gl_compatibility-medium-night-refine | 90 | 65.79 | 15.20 | n/a | 87.07 | 126.58 | 314 | 251670 |
| partition48-mobile-ultra-night-refine | 36 | 232.82 | 4.30 | n/a | 266.19 | 275.92 | 245 | 268295 |
| trial-gl_compatibility-medium-night-fast | 60 | 73.92 | 13.53 | n/a | 97.33 | 115.50 | 295 | 372387 |
| trial-gl_compatibility-medium-night-fast2 | 90 | 68.06 | 14.69 | n/a | 95.24 | 153.15 | 295 | 372387 |
| trial-gl_compatibility-medium-night-long | 180 | 73.75 | 13.56 | 6.39 | 99.21 | 154.93 | 295 | 372384 |
| trial-mobile-medium-night-warm | 60 | 85.12 | 11.75 | n/a | 106.10 | 129.35 | 219 | 374688 |
| trial-mobile-ultra-night-ultra | 36 | 236.65 | 4.23 | n/a | 251.82 | 261.26 | 226 | 389010 |

## Follow-up
See [MOBILE-ULTRA-FOLLOWUP-049.md](MOBILE-ULTRA-FOLLOWUP-049.md) for 120-frame matched Mobile Ultra measurements, rejected alternatives, and actual-renderer transform/color readback that supersedes the dummy headless hash. The verified Compatibility production path is unchanged; Mobile Ultra remains blocked.
