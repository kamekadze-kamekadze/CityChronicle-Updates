# POCO F6: 20-minute stock, stream-only and combined physical comparisons (2026-12-24)

All three reports completed. Raw compressed frame arrays were independently decoded; counts and threshold counts match. Both refined runs use source `3b5d9c4846e669707ceda636c38cb2a28fdb6f9e`, with the same Android Mobile Vulkan renderer, Extreme, native internal 2712×1220, scale 1, 4× MSAA, 60 FPS cap, adaptive disabled. Each has 13 route loops, 14 café entries, 27 completed paid rides (730 in-game currency), 100 logical residents; 146 purchases, 47 wages, 7 NPC transit arrivals, no reported asset/rig/build/route errors. Same route and fixture, not identical synchronized starting pose: combined's first sample already records 97.65 m walked and one transport ticket vs 2.64 m and zero for stream-only. Temperature unavailable. Single 20-minute series per variant, not a fully counterbalanced A/B; the physical combined result does not demonstrate benefit, and the regression is substantial enough to reject default activation. No assertion that all differences are caused solely by the grouping change.

| Metric | Initial | Stream-only | Combined (stream + 8 m vegetation batches) |
|---|---:|---:|---:|
| Raw frames | 54071 | 53872 | 49911 |
| Measured seconds | 1200.001194 | 1200.002535 | 1200.012379 |
| FPS |45.06|44.89|41.59|
| 1% Low FPS |18.68|22.12|19.45|
| P95 ms |35.10|35.13|38.58|
| P99 ms |41.38|40.86|45.98|
| Max ms |177.624|98.369|140.167|
| >50 ms |146|67|207|
| >100 ms |39|0|2|
| Median Draw Calls |549|541|809|
| Median primitives |1015141|1004462|1334417|
| Median shadow primitives |635460|629000 approximately|830735|
| Median GPU ms |17.77|17.88|19.38|
| Median CPU render ms |4.62|4.60|5.40|
| Peak PSS MiB |922.79|889.61|918.02|
| Cell builds |1898|971|978|
| Evictions incl LOD |1879|950|955|

The combined implementation's finer groups increased measured median Draw Calls by 49.5% and median primitives by 32.9%, despite identical authored geometry. FPS decreased 7.35%, >50 intervals rose from 67 to 207; day park GPU median 26.50→25.79 ms is not a net frame improvement. Day street 46.24→38.17 FPS, café 51.05→41.11, bus 39.52→34.01, park 35.12→32.25, waterfront 42.97→40.48, taxi 57.31→50.91. Night street 41.78→43.04, park 45.62→48.41; bus 40.50→37.45, café 46.06→41.98. These unpaired per-phase summaries are not same-frame ground truth.

Software park visual run [51576852265](https://github.com/kamekadze-kamekadze/CityChronicle-Updates/actions/runs/51576852265) completed capture and independent image verification with exit 0 on both. Same-scene 640×360 llvmpipe day mean RGB absolute difference [0.0556, 0.0503, 0.0317] and night [0.0887, 0.1173, 0.1057] on 0–255 values. This is visual evidence only, not Adreno performance. Prior combined workflow 51572413962 ended with software capture exit/settle failure; do not relabel that prior run as clean. Physical combined is rejected even with software visual parity.

## Exact long-interval analysis

Combined: all 8,364 intervals >33.3 ms retained, 2,570 operations, zero omitted/dropped. 35 of 207 >50 ms intervals intersected a logged stream operation (4 intersected play operations, categories not mutually exclusive). Largest recorded individual operation 21.788 ms. The two >100 intervals did **not** intersect any logged stream/play operation:

* First café entry, t=4.097 s, 102.529 ms; cafe/stream 3/6 µs, presentation 644 µs, simulation 37 µs. Next nearby intervals 93.424, 93.105, 80.398, 73.075 ms. Recurs in stream-only first entry (98.369 ms and subsequent 84.091/81.356 intervals), evidence for a separate first-visible/interior rendering problem; shader/pipeline/driver work remains hypothesis, not proven.
* Street night, t=641.021 s, 140.167 ms, measured subsystem work <1 ms; actual cause unproven. The same route pose also saw 75.356 and 73.673 ms day intervals. GPU synchronization or uninstrumented work cannot be inferred with certainty.

Stream-only exact traces: 5,040 long intervals >33.3 ms, 2,683 ops, no omitted/dropped. 6 of 67 >50 overlap stream, 1 play; max operation 19.958 ms. No >100. Streaming improvement remains the best tested baseline; this single run does not establish universal zero freezes.

Combined park-day median: 3,883,296 primitives, 2,655,436 shadow primitives (~68.4% by counts, not time), 1,130 draws, GPU 25.79 ms, CPU render 7.09 ms. Stream-only park-day 3,801,300 primes, 2,578,000 approximately shadows, 984 calls, GPU 26.50, CPU 8.02. Actual median counters do not sum pass costs; cannot conclude eliminating shadows would save 68% GPU time. All modes failed numerical district acceptance. No evidence of data loss. Peak PSS/short series does not prove leak.

## Decision and next hypothesis

- Keep stream-only as working basis; archive/disable 8 m regrouping by default, do not request redundant park-only repetitions unless uncertainty justifies them.
- Target the first café visibility burst separately, including explicit first-visible draw/pipeline, resource activation, and synchronized stage traces; don't count warm-up as success if latency was merely moved into measurement or loading.
- Investigate daytime shadow geometry/cascade overlap and same-quality batching alternatives; source district uses 4 parallel splits, distance 100 m, 4096 atlas, split blending. Any changed caster/cascade representation needs both visual parity and physical benefit before acceptance, without reducing resolution/quality/content or changing logical population/economy/saves. Park day remains below 40 FPS. The calendar catch-up and daytime NPC presentation are separate possible tails, not solved by graphics grouping.
- Full district gate still failed (phase FPS and 1% Low ≥25; combined also critical intervals). No full city expansion, migration, public release, or change to production update manifest.
