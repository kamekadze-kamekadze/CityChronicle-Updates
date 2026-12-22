# City Graphics Revolution — 0.4.9 development candidate
Base: public 0.4.8.6 / 77, main 94f97dc. Physical acceptance from owner: 10/10 required report checks; Share did not work and is no longer required.
## Transfer compatibility
| resource | main world decision | reason |
|---|---|---|
| Lab 0.4.8.3 residential building | cropped upper shell, decimated, fits original silhouette above 3.10m | retain ground floor layout/door/address/cutaway and original navigation |
| Taxi & bus | static external body decimated, source-aligned wheels, opaque glass | main world traffic roots and stop logic differ from lab vehicles; preserve existing movement/envelope; main game doesn't render a boarded cabin |
| Lab vegetation | derivative branching/leaf geometry, four materials, cell batches | avoid hero 7.5k triangle trees in whole city; no new navigation obstacles |
| Lab furniture | individually authored bed, sofa; original footprints/rotation/paint | no wholesale apartment replacement; original furniture IDs/actions remain |
| Lab person | not safely interchangeable | different bone names/rest transforms; current model has age, identity, clothing, actions, animated rig; one adult lab mesh cannot replace all 176 |
| Lab maps | shared albedo/normal/roughness, UV for imported models | only supported StandardMaterial3D features; Compatibility remains default |
| Lab street and full cafe/apartment shells | not substituted wholesale | offsets/doors/walkability, existing furniture and ownership differ |
## No change to game rules
All old route AABBs are indexed before presentation replacement. Old traffic roots and scale remain. No changes to host, economy, wardrobe IDs, save schema, network, lab app or signed update mechanism. All 176 residents remain.
## Export
Removed Share from both main/lab diagnostic panel; retained HTML generation/open/save/history. Android 10+ verified by owner in 0.4.8.6. Android 7–9 public Downloads unsupported; no misleading instruction to use deleted button.
## Readiness
First Mesa llvmpipe comparison revealed severe regression: square frame time 130.87→229.61ms (8 samples, fixed camera; not live Android). Independent review found wheel fit, taxi alpha, night windows, seat anchors, large tree batches and material ownership problems. Corrected wheel coordinates in source model space; opaque main-world glazing; adjusted bed/sofa mesh heights; registered lightglass; split tree clusters; private furniture materials; reduced geometry. Further regression and actual Android performance remain gates.

## Additional measured gate: not ready
After introducing authored UV instead of triplanar on imported material surfaces, matched 18-frame average frame times improved: overview 163.52 → 146.83 ms, square 143.16 → 140.41 ms, residential 144.60 → 132.41 ms. The longer 60-frame night repeat still regressed: 75.94 → 87.58 ms (+15.3%), P95 87.38 → 98.91 ms (+13.2%). This exceeds the requested software gate. A further geometry-batching trial reduced night draw calls from 300 to 288 but had 96.58 ms mean / 120.79 ms P95, and introduced white foliage in real render frames, so it was reverted. These are Mesa software measurements, not Android.
Signed internal APK at source a752c15 (same src tree after reverting trial): 93,150,189 bytes SHA-256 878a2b2911982087ce1fcedc87dcf311ddce615c60cf497dfa892b0b2b4abdaf, certificate matched official 0.4.8.6, v2/v3 and zipalign -P 16 passed. No release or update.json changes, because performance and artistic scope are not ready. The Godot SDK export warns about themed icon and optional Vulkan manifest attributes (same AXML values on previous official APK); physical installation not tested.

A separate night-emission batching attempt was independently reviewed and dropped draw calls to 284, but the 60-frame software run was 101.15 ms mean / 119.46 ms P95, so it was also reverted. The signed candidate is preserved and exact source tree restored. Public release gate remains closed until the art migration and comparable performance issues are resolved.

Final anchor regression: actual camera-independent character action test initially flagged the sofa because both arms shared one combined bounding box across the sitting area. The mesh groups were split into left/right arms and pillows while preserving the cushion at 0.759 m. The original unmodified interior character test then passed, along with construction-cycle and network-economy tests on isolated profiles. This does not close the measured night performance blocker.

Final signed candidate after seating-group fix: code 78, package org.citychronicle.firstday, Android ARM64, 93,146,093 bytes; SHA-256 f8461908eaa6193610edda4bd4aba67a3e6cd1dacd60c74c64982a5b053fdfbc. Certificate matched official 0.4.8.6; v2/v3, 16 KiB alignment and tools/apk_audit.py all passed. Source tree 5145b9775816bff0722fe62f97b2f1940c97821a. No public release or signed manifest published; do not install code 78 into the only production save while night regression remains.
