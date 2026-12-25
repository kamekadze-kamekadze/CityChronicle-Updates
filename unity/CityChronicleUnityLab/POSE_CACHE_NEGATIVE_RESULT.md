# CityChronicle Unity — Alpha 2 Pose Cache rejection

## Decision

Reject Pose Cache as a gameplay optimization after physical POCO F6 testing. Preserve the diagnostic mode for explicitly requested comparisons. Baseline Unity commit `3da626766960915f2bdf582dc9e37b90b2be6c56`, Godot stream control `3b5d9c4846e669707ceda636c38cb2a28fdb6f9e`. The Android build under test was `0.5.0.2` / version code 3; this report does **not** claim a new Android package or a new handset result.

## Physical evidence — received owner reports

POCO F6, Adreno 735, Vulkan, actual 2712×1220, MSAA 4×; street/day, 90 seconds each after warmup. Cache first, original ~25 minutes later. Thermal status unavailable, one run per arm.

| Metric | Original | Pose Cache |
|---|---:|---:|
| intervals | 4121 | 3147 |
| FPS | 45.78 | 34.96 |
| 1% low | 21.03 | 13.60 |
| P95 ms | 31.68 | 43.48 |
| P99 ms | 41.75 | 56.62 |
| CPU FrameTiming ms | 21.85 | 28.60 |
| GPU FrameTiming ms | 13.13 | 15.69 |
| frames >50 ms | 11 | 118 |
| frames >100 ms | 0 | 1 |
| max draw calls | 1232 | 1232 |
| max triangles | 1,881,215 | 1,881,207 |

Cache FPS reduced by 23.6%; P99 increased 35.6%. CPU FrameTiming includes waiting; GPU timings are asynchronous, not paired with an individual CSV frame. No proof of changed render work follows from the GPU timing rise. Max draw calls and triangles are nearly identical, but not a proof of identical device workload on every frame.

Raw interval check: within ±100 ms of nominal 5 s telemetry polling, original had 148 intervals, 11 >50 ms; outside these windows, 3973 intervals, zero >50 ms. Cache had 100 near-poll intervals (20 >50 ms) and 3047 outside (98 >50 ms, one >100 ms). Poll durations were ~25–36 ms original and ~31–52 ms cache. Timing association suggests diagnostic overhead is important and cannot explain all cache spikes; it does not prove causality. All intervals remain included. Original 15 s window FPS approximately 41.40/41.92/41.45/41.47/53.11/55.33; cache 35.76/37.15/33.19/39.03/32.50/32.14. This nonstationarity and the time/order difference preclude isolating clocks, thermals, background load or DVFS.

## Source findings (verified)

Before: `ReplayWorld` owned an optional dictionary keyed by each actor's immutable float-array identity. It decomposed each captured matrix once to position, scale and quaternion; each cached application retrieved the per-actor array then executed the same `Transform.SetLocalPositionAndRotation` and `localScale` writes. Original application decomposes each matrix then performs the same writes. Neither reduces skinning, renderer counts, draw calls, shadows, material work, NPC density, sampling rate, or screen resolution. Cache introduces managed array objects and dictionary lookup; raw trace matrices remain live. Allocation/preparation occurs before the timed diagnostic session. GC/working-set/cache locality, CPU frequency and thermal changes are hypotheses, not proven explanations. There is no instrumentation to attribute the reported GPU increase specifically to the cache; neither CPU waiting nor GPU changes establish a causal breakdown.

Measured from the **existing local trace**, not Android heap accounting: street 11 sampled frames ×43 actor records ×48 bone transforms =22,704 bone poses across 473 arrays (1.386 MiB raw matrices and 0.866 MiB added pose payload at 40 bytes each); park 32 sampled frames, 1376 arrays, 66,048 poses (2.520 MiB extra payload); full district 116 samples, 4466 arrays, 214,368 poses (8.177 MiB extra payload). Actual heap consumption adds headers, alignment and dictionary storage. These are neither PSS changes nor measured device memory overhead.

## Implementation

* `ReplayWorld.Apply` now has exactly one original-animation actor loop; no cache branch, allocation, lookup, decomposition precalculation or cache state stored in the world. `PoseCacheExperiment` is a separate opt-in owner of its dictionary/arrays and uses the common scene/root and finishing functions to preserve render/animation behavior.
* `InteractiveDistrict` selects its original or experimental pose driver on explicit mode transitions, not per bone or actor. Original is the startup default; exit to walking, error, disable, and reset remove the experimental delegate reference. The next ordinary autoroute starts in original mode. No cache object or retained cache payload exists in the original path; GC may reclaim released arrays later, not necessarily return PSS immediately. One normal delegate dispatch per changed source sample remains; absolute instruction-level overhead and device PSS after GC have not been measured. No forced full GC was added.
* `FirstPlayableSmoke` tests the actual controls: default rejected cache absent, explicit mode selects cache, return to manual removes cache, ordinary restart selects original. Existing exact RGB tests retain original/cached street/park comparison; walking, camera, five real scene captures and HTML export remain tested.

## Next experiments — not accepted into gameplay

1. **Observer cost first:** profile Java/MediaStore/memory polling individually; measure polling frequency vs deferred/low-overhead sampling with all frame intervals retained and explicit metadata. A/B telemetry only, not in combination with animation changes. Export continues to work and missing GPU/thermal data remains disclosed.
2. **Animation breakdown:** instrument batched pure matrix decomposition, transform application, animation/skinning and main/render thread markers separately with Unity Profiler/FrameTiming; measure overhead independently. Investigate unchanged/identical bone transform skipping or compact animation clips only if exact local/world transforms, culling/lighting and pixels remain identical. Do not change animation update frequency, NPCs or replay timestamps to win benchmark numbers. Per-frame comparisons can themselves cost more than writes; reject absent reproducible benefit.
3. **Rendering:** independently capture actual shader/skin costs, shadow passes, vegetation and lighting through supported URP/device tooling; optimize only demonstrated costs. Keep full 2712×1220, MSAA 4×, models/materials, lights/shadows and residents unchanged. Any ablation remains diagnostics only, never gameplay.

## Reproducibility and acceptance

Use at least 3 repeats per arm on the same physical phone, matched route, time, camera, NPCs, render size, MSAA and thermal/charging/background conditions. Alternate or counterbalance run order, stabilize temperature, log device counters when available. Record P95/P99 and all long frames alongside FPS, CPU/GPU timings, workload and memory. The earlier Editor/Vulkan test is functional/visual validation only, not handset-performance acceptance. Physical repeat validation is pending availability of an authorized device. No change to Godot, main, public release, saves or local packed art.

### Implementation validation (Windows, Unity 6000.3.31f1)

- Actual batch Vulkan Editor smoke on the changed sources succeeded (`FIRST_PLAYABLE_SMOKE_OK`, Python subprocess exit 0), with zero source C# compiler errors/warnings in the final log. Tested default A → explicitly selected B → exit/manual A → ordinary diagnostic A. The only owning reference to B is the selected pose delegate; the smoke checks its target is the original `ReplayWorld` after exit/restart. `ReplayWorld` has no pose-cache field, and the nested class has no static cache. This verifies the reference topology and selection, not a measured GC collection time or physical PSS reclamation.
- Physical Editor camera attachment 2712×1220/MSAA4, 116 route frames; park up to 33 captured visible NPC. Original and cached street frame 5 and park frame 100 were identical RGB and byte-identical PNGs. All five real scene snapshots (street/day, cafe, park, bus, street/night), manual movement and automatic HTML export passed. Independent report parser passed with 51 intervals over 2.0369 s; these were export/coverage checks, not a performance sample.
- All 20 Python unit tests passed. `git diff --check` passed.
- Every original local asset file (2476) matched its prior SHA-256 manifest, with no additions/deletions; PackedDistrict SHA-256 `012fd11c2c4bdce6eebc1b02124057fa07a00760847a03776c32c5b3cc87d7e2`. Previously delivered Alpha 2 APK still SHA-256 `d2323d4cbb1427935a6eef11869d8635c72438eefd83ce603c921a0f92002c65`; not rebuilt or replaced. This change is **source + Editor test only**. ADB listed no connected devices; three-repeat hardware validation remains pending.
