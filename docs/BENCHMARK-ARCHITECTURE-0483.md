# Architecture assets 0.4.8.3

All assets in architecture483_assets are original CityChronicle authored Blender
geometry, using UV projections and CityChronicle-authored material maps also used
by 0.4.8.1/2. No game assets or third-party content added.
Rebuild with Blender 4.3.2: `blender -b -t 2 --python tools/make_benchmark_architecture_483.py`.
The prior four assets are unchanged for comparison.

- In 0.4.8.2 two independent open satin/quilt grids cross within the top bed
  footprint; sofa throw also penetrates its supporting upholstery. The original
  white patches reproduce in Godot 4.7.2 at exactly the same camera and
  lighting. The candidate draws one closed, regularly indexed shell per cloth
  item with a constrained drop over the front and side edges, and no competing
  overlaid sheet. Cotton uses reduced micro-normal strength.
- Two coplanar oak floor slabs overlapped in the bedroom/lounge area. A single
  continuous slab replaces these surfaces.
- The hall and bath fittings now have mounting partitions. Presentation
  ceilings, front envelope panels, and fixed roof lamps share one visibility
  group. `set_apartment_view(stage, eye_level)` defaults to overview cutaway;
  real light nodes stay alive in both modes. This script has no effect on
  saved apartments or normal city assets.
- Café viewing test places the camera inside, after the façade to face the
  coffee bar; it does not obscure the frames with bright foreground geometry.
  The coffee bar gets an original curved steel espresso housing with group heads,
  steam wands and tray slots, a grinder, layered pastries under one bent glass
  surface, and a compact POS. The old default generator still builds the previous
  showcase without the new optional equipment callback. The trees now use explicitly
  branching trunks with silhouette leaf geometry and small grouped detail.
  Indoor planters have separate stems and leaves. These are authored via
  Blender Python, not imported third-party scanned models.
- Old/new independently render with QA `tests/capture_architecture_0483.gd`
  (copy to project `qa/` and set `CC483_ARCH_SHOTS` to writable output).
  `tests/benchmark_architecture_0483.gd` checks actual imported groups, lighting,
  textures, cutaway before/after, and materials at different quality settings.
  Software Compatibility screenshots are not Android benchmarks.
