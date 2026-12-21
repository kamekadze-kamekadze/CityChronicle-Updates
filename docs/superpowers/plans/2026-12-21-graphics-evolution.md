# Graphics Evolution 0.4.8 Implementation Plan

**Goal:** Deliver a visual-only Android upgrade from released 0.4.7.2.
**Architecture:** Keep Compatibility as default; use declarative lighting by visual time, shared material channels, local-only graphics profiles, isolated regression worlds. Do not change navigation, layout IDs, NPC authority, economy or save schema.
**Tech Stack:** GDScript, Godot Compatibility / Mobile comparison, Android ARM64.
**Spec:** `docs/GRAPHICS-EVOLUTION-PRO-1.0.md`.

- [ ] Record release base, settings and same-camera city/interior before images; measure engine and render-device availability.
- [ ] Test cyclic lighting at day boundaries and under cloud cover, then integrate in `district.gd` and in-place `flat_view.gd` lighting without replacing viewports.
- [ ] Test material reuse and old furniture color ownership; apply original materials to a live city block and existing interior. Document asset provenance and palette.
- [ ] Test profile migration, supported FPS caps and world invariance; integrate minimum/ultra, genuine quality knobs, and supported scaling without touching HUD.
- [ ] Capture baseline/candidate on the same renderer and scene. Repeat interior and NPC regressions; compare APK contents if Android build is possible.
- [ ] Do not publish until matching cert, version/code, hash, packaged assets and both in-game update routes are verified.
