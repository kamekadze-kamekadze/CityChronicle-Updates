# 0.4.9 — visual migration / verification
Baseline main 94f97dc (0.4.8.6, code 77), Android Compatibility and separate Mobile lab. Owner acceptance: 10 diagnostics checks confirmed; Share action removed. No save/network/host/NPC registry changes.
- RED test report panel without Share, retained save/open/history. Keep Android intent helper internal; old Android explicit unsupported Downloads rather than nonexistent UI.
- Reuse 0.4.8.3 original lab geometry only where compatible: upper residential shell cropped above ground floor; taxi/bus exteriors scaled inside original traffic envelope; separate vegetation and furniture meshes using lab modeling utilities. Preserve existing doors, navigable footprints, interactions, furniture anchors, skin/appearance IDs and working animation rigs.
- Reuse laboratory material maps selectively at shared static surfaces, preserve authored user colors, use bounded texture tier and static batches. Check shader/renderer support; no new renderer switch.
- Check old/candidate snapshots using same camera, scene, profile and test save. Preserve current quality and performance; unsupported/unsafe migration remains lab-only and is explicitly documented.
- Verify targeted visual/route/animation/report/save/update tests and independently review; publish only after safety and regression gates.
