# Vegetation A/B lane — far-tree prefix culling, not a density change

Baseline: diagnostic branch 7266afb, Godot 4.7.2. The owner's prior +7.83 ms
daytime GPU differential was measured with vegetation switched **off**. It is
not an achievable saving demonstrated by this candidate.

## Why this candidate and why not simply smaller MultiMesh bounds?

Production `src/original_landscape_049.gd:64–165` fits authored GLBs at each
anchor, with a per-part MultiMesh in an 18 m cell. Each native far part uses the
same custom AABB as the near part, the 24 m transition has 3 m hysteresis.
Moving or shrinking that box risks changing native LOD. Moreover, Godot's
[Mobile render list](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_rd/forward_mobile/render_forward_mobile.cpp)
uses instance bounds when selecting imported mesh LODs. Keep all renderer
bounds, mesh data (including internal LOD indices), draw order and IDs unchanged.

The candidate only accepts exclusively owned, tagged far pine MultiMeshes with
native shadows already OFF, whose unlimited visible count it can restore
exactly. Near trees and shadow casters are excluded. In each cell, 4.5 m bins
hold conservative AABBs of **every transformed mesh part**. Main-camera frustum
planes identify only bins strictly separated by more than 15 cm. In a cell
crossing the frustum boundary, find the last index in any potentially visible
bin; skip only the suffix after it. All earlier trees, even hidden ones, remain.
All-outside cells are left to Godot's original native culling and never counted
as wins. The change writes only `visible_instance_count`, leaving even GPU
instance colors, custom data and IDs intact; no extra nodes or draw submissions,
no new material/geometry/resources, and no per-frame SceneTree traversal.

The implementation is scoped to the static, single-city-camera diagnostic
fixture. It refuses additional active city viewports, reflection/GI probes,
unknown/shader/growing/billboard materials and non-default external instance
counts. The game uses independent worlds for UI/interior viewports. It should
not be promoted to arbitrary mutable worlds: moving trees, concurrent views,
reflections or another owner of visible counts would need explicit invalidation
and multi-camera support. CPU time spent running the cull is part of the timed
A/B run. With the original per-cell order the safe suffix may be short, so the
candidate might yield little or even regress on-device. Do not promote without
both frame and image parity evidence.

## Verified

- Red fixture (missing candidate); green isolated Godot 4.7.2 headless test:
  checks unchanged model/LOD parameters and source MultiMesh, exclusion of
  near casters and shadowed far parts, camera movement immediately restoring
  straddling instances, exact rollback and rejection of an external prefix.
- Second run with the real game city in a clean XDG data directory, 48
  center–park–center poses (headless, 2712×1220 requested; not a physical
  render). Original placements: 1,574 forest + 58 trail + 6 garden = 1,638
  trees. 560 eligible far material batches, 140 eligible 18 m cells, 6,512
  material-part instances. Some single-tree/singleton cells do not qualify.
- Independent eight-corners/frustum-plane oracle verified **9,596** excluded
  part-instances across 48 poses; maximum in a pose **288**. Zero
  discrepancies; every native MultiMesh and its full original count restored.
  These count parts, not unique trees or triangles. Native LOD, cutaways and
  occlusion may keep some of these batches out of the native draw list anyway.
- For this single headless CPU run, mean `sync_frame` wall time ~0.402 ms/pose.
  This is not Android cost, hardware FPS, GPU gain or an SSIM result. The
  headless dummy backend does not expose meaningful GPU-buffer readbacks; RID
  identity and untouched transforms/materials are checked, with actual render
  and matched image comparisons left to the APK on-device.

Reproduce from repository root in an isolated datadir:

```
XDG_DATA_HOME="$(mktemp -d)" godot --headless --resolution 2712x1220 --path src \
  --script ../tests/graphics_opt_vegetation.gd -- \
  --city-graphics-candidate-049 --vegetation-real-city
```
