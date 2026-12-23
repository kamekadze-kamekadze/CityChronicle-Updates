# Mobile Vulkan software diagnostic (not Adreno)
Godot 4.7.2 pinned, Mesa llvmpipe Vulkan 1.4.305, 960×540 Ultra, actual production city (176 persistent, 24 visible professional NPC), frozen camera and rain, no FPS cap, 2 warm and 3 measured frames. Same visible pass 1,966,970 primitives in all 3 cases. Median wall frame 1695.312 → 987.849 → 1545.459ms; measured GPU sample median 1758.596 → 955.683 → 1614.742ms, asynchronous sample not exact frame cost. Shadow primitives 3,216,526 → 0 → 3,216,526. Restored and intact PNG pixel arrays identical (100%, MAE 0). Diagnostic disabled real sun shadows; **no production change**. Too few frames for tail metrics, not Android or a release-performance comparison. JPG screenshots are actual PNG captures converted for evidence size.

Original PNG SHA256:
- intact_start: b21cb8cbe376f9dbb3a5e5562ec08e7c54411eff6dfe2b79d36cf1b4abb763e3
- without_shadows: ddf2f4c2b9b579704bd348abea65d13d0082abfe80a6ad1c968f50dd3f417d94
- restored_shadows: b21cb8cbe376f9dbb3a5e5562ec08e7c54411eff6dfe2b79d36cf1b4abb763e3
