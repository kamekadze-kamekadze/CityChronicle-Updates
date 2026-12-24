# Quarter 0.5.0 • River Street district (stages 1–5)

Private lab scene; not a replacement saved map. Local X/Z metres, north at −Z. Visual cells cover 144 × 104 m in 30 cells with 24 m spacing (last row clipped to 8 m). Permanent walk barriers and interaction locations are immutable plan data; a render transition cannot remove walls or household identities.

| Zone | Coordinate (X,Z) | Access / scenic purpose |
|---|---:|---|
| Apartment No. 17 (four storeys) | −48, −18 | 0.4.9.6 residential_4 original double-facade model, garden approach at −48.615, −12 |
| Café «Липа» | −18, −12 | Approved 0.4.8.3 café, native orientation/scale. Actual front door +0.83,+4.22; approach −17.17, −6.45. Existing room fixtures used by separate interior owner. |
| Three private dwellings | 17,−17 / 36,−23 / 54,−17 | Professional property renderer; 12×8 lots, stucco/wood/brick finishes, pitched/shed roofs, original glazing, frames, plinths and sills. Isolated lot definitions, no property or save edits. |
| Two bus shelters | −15,5 / 35,5 | Original street furniture, distinct «Липа» and «Парк» route plates, signs and clear boarding pavement |
| Park | 29,20 | Shaded walk, planted borders and original benches beside cross-park gravel path |
| Quay | 0,34 | Long pedestrian boardwalk; continuous terrain and sinuous riparian sand/stone/wet bank into river |
| Player start | 0,10 | Paths toward arterial, park, riverside and café. Crosswalks at x=−32 and 8. T intersection, apartment parking bays, detached driveways. |

**Static asset inventory/rights:** No external footage, models, textures or music. All imported source artwork is already part of the original project: `res://benchmark/architecture483_assets/cafe.glb`, the original 0.4.9 residential block, tree/crown, shrub, flower and bus-street kit in `assets/city_original_049`, existing architecture PBR finish maps, and `cottage_shell_046.gd` professional property kit. See project ASSET_LICENSES.md. New single-pass opaque water shader uses lighting, sky environment, normals and two scale bands of ripples; no second camera, SubViewport, screen color texture, or planar city rerender.

**Rendering ownership.** Full/medium districts use actual material-stratified meshes; medium removes named fine details/near-only pieces and uses camera-selected imported mesh LOD. The horizon retains independent 3,828-triangle café and 5,964-triangle apartment facade extracts (original source topology), plus low-detail cottage roof/wall/glazing surfaces created using the same lot/gable equations. Distant/full facades are mutually exclusive per landmark in world_stream.gd. Low pasture ridges and separated groves enclose the river landscape. Each distant pine has 479 triangles (the inherited far source: 4,306), with four original opaque bark/foliage colors, and does not cast a shadow. Structural counts are not evidence of GPU time. District trees, shrubs and flowers are grouped by asset part and *cell*, not whole-city. The night practicals are bounded local unshadowed fixtures; main sun retains directional shadows. Material finish references are weak beyond an attached landmark; cottage and vegetation prototypes have fixed finite cardinality. No adaptive resolution or experimental subsystem mutates the production game.

**Reproduction:** From repository root, `python tests/050-district/layout_contract.py` checks source/GLB provenance. `python tools/050-district/far_architecture.py && python tools/050-district/valley_pine.py` deterministically rebuild the three derived GLBs. After importing the isolated project with Godot 4.7.2, run `godot --headless --path STAGE --script ABS_PATH/tests/050/layout_playtest.gd`. This checks 30 cells, distant/near shell ownership, 53 designed tree anchors, 2 transit shelters, 9 practicals, 3 private homes, one café, and all nine arrival points outside hard wall footprints. NPC state, GL error monitoring, interior flow, shadow image parity and actual POCO FPS/heat are separate gates. No claim of legacy-map area increase: this is a test quarter, not the full city. The lake, second apartment, additional functional public buildings and financial migrations are intentionally beyond this gate.

## Measured activation, not phone FPS

The original real streamed headless route reached **103.790 ms** for one synchronous cell operation. A fresh Godot 4.7.2 full-cell scan identified apartment cell `1:1` at **138.433 ms** and café `2:1` at **47.062 ms**; second pass after freeing cells was **59.517 / 44.378 ms**. Other cells in that first pass were ≤9.476 ms. These distinct runs are not frame-by-frame comparisons.

The isolated paired test (`tests/050-district/landmark_activation.gd`, run in two fresh processes with `-- baseline` and `-- prepared`) measures different phases explicitly. Original high-resolution assets and populated geometry are unchanged.

| Identical landmark, three observations each | Baseline main activation, median | Prefetched main activation, median | Prefetched first activation |
|---|---:|---:|---:|
| Four-storey apartment | 67.927 ms | 50.419 ms | 65.563 ms |
| Café «Липа» | 35.981 ms | 29.757 ms | 29.757 ms |

Actual first prefetch waited 31.229 / 21.734 ms across multiple event-loop ticks; max individual main-thread readiness calls were 0.063 / 0.057 ms. At most two building packs are requested; after simulated eviction both were released (zero in flight/retained, no failures). Horizon construction took 195–219 ms in these tests, separately before gameplay; this startup cost is not zero. These are **small headless samples**, not proof of a comparable GPU/Android improvement. Scene/material activation can still exceed a 16.7 or 25 ms target. Reproduce on POCO, measure the remaining preparation subphases before redesign, and do not roll out city-wide on these numbers. Raw values and physical landmark assertions: [layout-measures.json](layout-measures.json).
