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
