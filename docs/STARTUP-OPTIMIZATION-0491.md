# Startup and vehicle geometry – 0.4.9.1

## Accepted changes
- The normal startup path keeps the existing opaque 2D progress overlay and disables only 3D rendering during construction. The previous viewport state is restored at boot completion or scene exit. No render profile, quality, camera or save values change.
- Professional street installation now has a shared ordered synchronous implementation for tests/other callers and a staged coroutine for real startup. Nav indexing, professional base, residential, landscape, commercial, skyline, street modules, completion, and static visual batching have individual boundaries. The world cannot be entered until boot_ready remains true.
- Bound eight repeated-use or first-use original architecture/vegetation PackedScene requests, sequentially threaded before installation. Temporary references cleared as soon as installation ends. No global unbounded resource cache.
- Boulevard's eight walkers, static work, ten cars remain in original ordering; staged mode yields between operations. Synchronous caller compatibility retained.
- Vehicle bake assembles the same transformed vertices in native Godot packed-array operations; typed normal/index arrays resized once per source mesh. Geometry, materials and animated pivots untouched.

## Evidence (Godot 4.7.2 headless software)
- Initial A/B: legacy 25,673ms total, 6,844.9ms maximum gap; staged 14,875.7ms total, 3,448.6ms maximum gap. Tests passed 65 towers/3D restoration/12 resource jobs, no errors. Results from sequential cloud runs; page cache and scheduler conditions not controlled.
- Baseline targeted professional install 6,680ms; boulevard 4,128ms. Staged professional install up to ~955ms individual substage in first measurement.
- With staged boulevard loops, later run during concurrent tests showed 52,670ms total and 2,761.5ms maximum gap; high CPU contention makes total boot time and p95 not comparable to earlier runs. Per-car CPU work remained up to 2,491ms before native bake optimization.
- Vehicle geometry test: four builds (coach, taxi, coach, sedan) 1,508.1ms baseline vs 431.8ms first optimized, 1,039.7ms second optimized under variable contention. Byte-identical SHA-256 of all mesh vertex/normal/index arrays, same triangle counts 25,216 bus, 68,300 taxi, 67,620 sedan. Actual bus boarding and doors passed; isolated taxi pickup, dropoff, route and doors test passed; benchmark vehicle validation (models, animation, materials and lighting) passed.
- Final staged run after native vehicle bake: 29,118.9ms total, 1,926.3ms maximum gap, 63.3ms P95 under concurrent cloud activity. Maximum individual car build 789.7ms (previous observed 2,491ms); both samples differ in scheduler conditions. Professional base 1,748.2ms and finish 1,868.1ms are now the most expensive measured construction chunks. 12 requests completed, 0 errors, all world/cache assertions PASS.
- Test startup budget preserves references and confirms professional original city, 65 towers, 10 vehicles, eight walkers, and no resource job error. No physical Android or GPU performance claimed.

## Remaining limitations
- CPU construction of individual substage meshes, renderer first-shader/pipeline work on the first visible frame, and resource loader bandwidth remain possible startup bottlenecks. Physical maximum startup frame and thermal targets not established. Rendering is not merely lowered; the 3D background is skipped only while an opaque overlay covers it.
- Main menu retains existing city background, so it is still not shown until consistent complete world visual initialization; no partial-world menu or save semantics altered.
- A full offline vehicle prototype cache or offline transformed street baking could yield further gains, but would need independent mutable door/light metadata and source resource integrity validation. Neither is advertised as implemented.
- No graph/software result is treated as physical Adreno evidence.
