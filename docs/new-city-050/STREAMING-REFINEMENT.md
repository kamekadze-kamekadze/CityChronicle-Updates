# District residency refinement: isolated physical acceptance candidate

## Evidence and attribution

The original 20-minute POCO F6 report contains 1,898 whole cell builds, 1,879 evictions including swaps, peak 26 roots and 148.183 ms maximum observed main-thread cell operation. Of the 1,897 build-count increments observed at 1 Hz (one later build is in the final state), endpoint phase attribution includes taxi 726, street 621, bus 210, park 210, waterfront 78, café 22, calendar catchup 7; the first sample already includes 23 builds. These are *interval endpoint labels*, not proven subsystem timings. Short café entries commonly left 9 resident cells from 23, then the first exterior sample was back at 22. This establishes unnecessary lifecycle work as a candidate, not that every long frame is caused by it.

## Independent streaming switch

- At a brief café entry, the stock window region and overlapping café-shell visibility mask are applied immediately. For up to 8 seconds the existing out-of-window roots may remain hidden, counted against the same 26-root capacity. The lease never creates geometry; prolonged visits or capacity pressure release the masked cells. No detached-cell cache is added. Logical residents/transport are unaffected.
- Existing full roots retain original geometry; exact near-only detail nodes/flower batches are tagged by the art adapter and switched when moving between levels. A cold Medium root still omits its near-only geometry and may need one Full build later. It can then retier. This reduces CPU re-creation; hidden detailed geometry may remain resident longer, so hardware PSS must be evaluated, not inferred.
- All stock distance thresholds, velocity lookahead, camera, resolution, MSAA, shadows, materials and content are kept. Candidate retier uses the same visible tier, and the short interior lease keeps the same exterior visibility envelope. Optional park/proxy candidates are separate switches.
- Each actual operation (build/swap/retier/eviction/café mask) now records start and end monotonic microseconds, process frame, cell, tier from/to, build/attach/retire subdivisions, focus, and interior flag. A 256-entry queue is drained by the report collector; overflow count is explicit. Times describe CPU operation intervals, not GPU time or sole causation of a long frame.

## Reproduction

On imported Godot 4.7.2 resources, run both test variants in fresh processes, with the same environment and hardware:

```sh
export CITY050_ROUTE="$PWD/tests/050-district/stream_route_poco_fixture.json"
"$GODOT" --headless --path "$STAGED_PROJECT" --script "$PWD/tests/050-district/stream_replay.gd"
"$GODOT" --headless --path "$STAGED_PROJECT" --script "$PWD/tests/050-district/stream_replay.gd" -- --stream-candidate
```

Both runs use interpolated 1 Hz positions and café flags from the original 130–214s owner route (no player profile/save identifiers). 30 simulated updates/s and two passes, with actual Godot asynchronous resource preparation. Linux CPU operation timings, counts and sampled process RSS/PSS are diagnostic only. Cold and warm loops are recorded separately; the true physical route's camera and precise subsecond velocity were not recorded, so this is a controlled approximate replay rather than an exact frame reconstruction.

The synthetic stock lifecycle test passed; the additional hidden-lease contract saved 10 whole builds on one short synthetic visit with identical visible cell counts, expired after a long visit, and respected the cap. This does **not** establish the physical 40/45 FPS or zero-stutter gate.

### Imported real-asset replay, 4.7.2

[Full measured operation and per-cell tables, including engine diagnostics](evidence/stream-replay-linux.json).

| Metric | Stock first / second | Candidate first / second |
|---|---:|---:|
| Cumulative whole builds | 102 / 196 | 69 / 112 |
| Cumulative retier operations | 0 / 0 | 33 / 71 |
| Cumulative evictions incl. swaps | 78 / 172 | 45 / 88 |
| Total operation CPU time per pass, ms | 397.377 / 308.273 | 328.242 / 202.798 |
| Operation P95, ms | 11.974 / 5.185 | 6.773 / 3.462 |
| Operation P99, ms | 53.224 / 56.359 | 60.229 / 46.482 |
| Maximum recorded operation, ms | 56.261 / 60.425 | 70.257 / 48.825 |
| Sampled peak Linux PSS, KiB | 186011 / 198447 | 185051 / 197523 |

Both test processes returned 0 with all scripted assertions passing and the same 26-root cap. Candidate avoids 84 whole builds (42.9%); measured total operation time is 24.7% lower across the two passes. **This comparison is provisional:** stock reported null-mesh and RID errors from Godot's dummy renderer, including one leaked dummy RID; candidate log was clean. The apartment (1:1) and café (2:1) still dominate the expensive individual operations; the candidate's cold maximum and P99 were worse. There is no evidence here of eliminated frame stalls, a physical FPS improvement, or long-session PSS improvement. The exact visible-tier architecture is suitable for the next independent device A/B test, not acceptance or release.

### Follow-up: actual landmark material construction

A separate six-iteration × two-resource stress probe reproduced the original landmark implementation in test code, with independent timing around actual GLB load, PackedScene instantiation, texture/material overrides and release. It specifically excluded game frame timing and used fresh processes. The median repeated finish construction dominated on stock (128.134 ms) compared with PackedScene instantiation (0.182 ms). Keeping the exact source material and already-built immutable finish handle reduced repeated finish construction to 0.011 ms in the isolated probe, with 16 of 32 allowed entries and 83 hits. Cold finishes still cost 174.338 and 56.651 ms. The stock dummy renderer produced null-material diagnostics, candidate clean, which makes its absolute timing provisional. [Raw breakdown](evidence/landmark-material-breakdown.json).

The refinement is scoped only to residential_4.glb and cafe.glb, enabled only by the separate streaming candidate selection. It retains no PackedScene, mesh, Node, transformed geometry or newly enlarged active-cell capacity. It does retain the base and finish handles (and therefore their textures) within an explicit 32-entry cache for the district lifetime. Strong base identity prevents stale-instance-ID aliasing, and the existing exact material configuration is reused, not approximated. Turning off the switch clears the cache. This intentionally exchanges some bounded resource residency for avoiding repeated synchronous map construction; it must still be assessed on hardware, especially memory and first-use cost.

### Final bounded-material candidate: real parity and replay

[Measured parity and repeat route after overlay of runtime commit bf3df2d](evidence/stream-material-cache-linux.json). Against the earlier streaming candidate, with identical interpolation and no park variant:

| Metric | First pass before / after cache | Second pass before / after cache |
|---|---:|---:|
| Total operation CPU time, ms | 328.242 / 331.922 | 202.798 / 71.944 |
| Operation P95, ms | 6.773 / 5.873 | 3.462 / 2.893 |
| Operation P99, ms | 60.229 / 85.717 | 46.482 / 5.124 |
| Maximum, ms | 70.257 / 93.069 | 48.825 / 8.662 |
| Sampled peak Linux PSS, KiB | 185051 / 186579 | 197523 / 198959 |

Warm landmark maxima: apartment 46.482 → 2.710 ms; café 48.825 → 2.176 ms. The warm aggregate fell 64.5%, with 16 retained material records and 78 hits, no additional cell roots, and sampled peak PSS +1436 KiB. Both candidate runs clean; the older initial stock trace had dummy-renderer diagnostics as noted above. The property test compared all stored material parameters across both original professional landmarks and both detail levels; checked exact source/material identity, no mesh/node handle in the cache and release after mode disable; passed (131 hits, 16 records, 0 errors).

The repeated path benefit is strong enough to test as part of the streaming variant; the first pass worsened in the worst event, and async preparation wall time was higher in this run. No cold-start or Adreno FPS acceptance is inferred. The laboratory does not force precaching the whole district or lower quality to hide first-use cost. Android acceptance remains specifically pending.
