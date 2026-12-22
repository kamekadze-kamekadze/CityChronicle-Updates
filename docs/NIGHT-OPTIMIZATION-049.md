# Night Graphics PRO — exact atmosphere update optimisation
Working source, public updater unchanged. Godot 4.7.2 official source confirms ProceduralSkyMaterial setters forward material params even for identical values (scene/resources/3d/sky_material.cpp), RD material_set_param queues updates (servers/rendering/renderer_rd/storage_rd/material_storage.cpp), and fog energy setter uses C++ float and forwards fog updates (scene/resources/environment.cpp).
Main landscape.update() ran on every processing frame and rewrote the same six properties. The new guard compares actual current properties, not just cached inputs, so external District changes still get corrected. Fog energy is compared to the exact float32 representation used by the setter. No change in illumination, horizon, fog, textures, profiles, NPC, save or navigation.

## Verification
- Red before implementation: atmosphere guard absent. Green after: five day factors incl. twilight, exact equality to original formulas; five repeated frames per state perform zero setter calls; externally set fog is corrected.
- Actual isolated cloud Vulkan Mobile Ultra renderer audit, same frozen scene with repeat of landscape.update() each measured frame: 60 warmed frames candidate 275.51 → guard 235.02 ms (−14.7% frame time), P95 314.09 → 261.95 ms, max 366.80 → 311.26; latest viewport software GPU average 265.72 → 226.52 ms. Cloud PSS 2865146 → 2852654 KiB. Not Android FPS or live full-game route.
- Image difference map shows only NPC animation/placement and a vehicle (different initial snapshot), with the entire static geometry and lighting unchanged. Exact resource test is the stronger assurance of no visual setting changes.
- Independent reviewer confirmed safe exact property comparison, preservation of district writes and correct float32 semantics, no navigation/save effects; no blocking issues found in this small guard. Further matched repeated tests necessary for full release.

[Raw sample arrays](evidence/sky_guard_049.json). This is one completed working-source optimisation; other render trials and Mobile Ultra regression gate remain under investigation.
