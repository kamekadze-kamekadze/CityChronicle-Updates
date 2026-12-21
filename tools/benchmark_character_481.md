# Elena, original benchmark asset

- Authored for CityChronicle with Blender 4.3.2 and the procedural source
  `tools/create_benchmark_character_481.py`; regenerate with
  `blender -b -t 2 -P tools/create_benchmark_character_481.py`.
- Original pointed sculpt surfaces, clothing, hair, and eyes (no external
  resources), shared 256 px tangent-space normal textures for weave and
  skin, and 18 PBR materials. Four joint areas have explicitly blended
  weights. Runtime GLB models use the project's own asset terms; the
  procedural source is kept outside the APK. No game-extracted or
  downloaded visual assets.
- Full model: 36,539 exported vertices / 64,900 indexed triangles; lighter
  derivative: 11,733 exported vertices / 19,456 indexed triangles. Both
  have 18 surfaces and the same 18-bone skeleton. These counts are from
  Godot 4.7.2 mesh arrays at highest detail, not Android frame statistics.
  Exact source files: 2,319,708 B full GLB; 756,960 B comparison GLB;
  105,784 B shared normal maps before Godot packaging or ZIP compression.
- Stands at 1.77 m with +Z as forward. Godot poses blend for walk, run, sit,
  idle and turn; the two orbit bones deform for a blink. Demonstration
  animation does not use capture data or production foot-placement IK.
- Headless Godot 4.7.2 verified 18 bone names in both variants, different
  thigh quaternion after walking, eye compression around blink time and
  pelvis displacement after sitting. Blender portrait render was inspected
  for scalp gaps and corrected before final export. Not a physical Android
  deformation or performance measurement.
