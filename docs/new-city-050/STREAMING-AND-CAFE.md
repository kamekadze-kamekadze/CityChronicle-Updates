# Stage 1–5: what is actually resident

Only the isolated district scene uses this adapter. Neither the player save nor any simulation object belongs to `world_stream.gd`. Removing a cell removes its visual Node3D subtree and references; existing resources still referenced by another live cell, the café, the horizon, or an explicit bounded art cache can remain in memory. A cell-eviction count is **not** a measurement of freed bytes.

| Visual form | How it is selected and retired |
|---|---|
| Near | Distance to the footprint of a 24 m cell ≤17 m; keep an existing full cell until >23 m. Build the actual detailed district artwork. |
| Medium | Distance ≤47 m; retain an existing representation until >54 m. Build art's medium representation, not a duplicate full scene. |
| Far | No near/medium cell root. Keep the fixed ground, street and river mesh batches. Far landmark nodes appear for their own cell only when neither of the other representations is attached. |
| Window | In the café retain its neighbouring cells and the +Z-facing avenue within the front-window region. Hide other streamed cells immediately, then release them normally. Use the same outdoor world and camera, not another viewport. |

Motion predicts ≤0.85 s and ≤8 m ahead, near before distant. Replan after moving 1.5 m, changing the lead by 2 m, or changing mode. Each update processes at most one pending cell action and retains at most 26 near+medium cell roots for the 30-cell plan. A replacement is built detached; old and new are not rendered together. The cap is a **residency/operation cap**, not a millisecond guarantee: individual Godot scene instantiations, synchronous first-use art loads, GPU uploads, and frees can still overrun a frame. Counters include maximum/last main-thread cell operation cost, cells by level, horizon, far landmarks, rejected builds and queue depth. Native rendering counters and P95/P99 must come from the phone.

## Café

The shell origin is (-18,0,-12); the source model has its actual glazed entry at local X=+0.83, Z≈+4.22 (`tools/make_benchmark_architecture_481.py:cafe` and `tools/make_benchmark_architecture_483.py:cafe`). Interaction on the sidewalk is at (-17.17,0,-6.45); the entry point is on the public aisle at Y=0.23. The controller uses the original 0.4.8.3 café, including furniture, equipment, glazing and roof. It preserves normal/roughness and full-size colour maps for the authored stone, oak, brick, plaster and cloth finishes. Five local pendants match the original fixture positions and intensity. Interior and exterior are never drawn atop each other.

At 21 m, the loader starts asynchronous requests. It checks for completion **before** calling `load_threaded_get`. Model instantiation is one measured main-thread operation; finish applications are sliced to up to four meshes per update. No loading or node creation is performed by the entry button. The hidden prepared room is released beyond 31 m after pending I/O completes; only one room can be cached. Remaining near the door keeps it warm for immediate re-entry. Admission failure keeps the player outside. No SceneTree access from a worker. Day/night, resident identity, bus/taxi state and logical venue membership remain outside this presentation adapter.

## Checks

From the repository root with imported resources in `src` and an independent writable `XDG_DATA_HOME`:

```sh
"$GODOT" --headless --path src --script "$PWD/tests/050-district/stream_invariants.gd"
"$GODOT" --headless --path src --script "$PWD/tests/050-district/cafe_lifecycle.gd"
```

The first check uses a synthetic mesh factory to isolate one-operation budgeting, residency bounds, hysteresis, landmark exclusion, café masking, interior/walk-away eviction and ownership. The second opens the **actual** imported café twice, verifies its material triplets, glazed frontage, real fixtures, movement bounds and resource release. Neither check establishes visual parity, hardware memory reclamation, warm/cold FPS, or the 20-minute physical performance gate.

### First measured functional run (Linux headless; not the hardware gate)

[Raw JSON, version-pinned](evidence/stream-lifecycle-linux.json): both real-asset tests passed. Each of two full café cycles loaded 41 mesh nodes, including 12 fully mapped authored surfaces, then released the room. Maximum synchronous preparation slice: 2.387 ms in this run. The five point stops held 20 / 23 / 18 / 14 / 22 cell roots after convergence; inside the café this became 9 (4 full, 5 medium). Peak transient residency was 26/30. There was **one operation as long as 103.790 ms** across this headless route; an operation limit does not solve an expensive individual cell. This is a main-thread activation observation, not Android FPS, and not evidence that the 20-minute route is stutter-free. The device report and a finer cold/hot per-cell trace are needed. The separate synthetic residency regression also passed (43 builds/evictions, peak 26/30).
