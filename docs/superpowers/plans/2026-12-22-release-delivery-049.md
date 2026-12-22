# 0.4.9 Release Delivery

Approved transition: old updater continues to retrieve a signed APK smaller than the GitHub regular blob limit (100 MiB). The new client retrieves a pinned, SHA-256 verified graphics package automatically before it loads the world, and future releases use GitHub Release assets. No manual install/download of a file outside the established in-game updater; no altered application package, signing certificate, saves, simulation, or graphical quality.

- [ ] Unit test the new manifest field, length/hash checks, fixed GitHub release URL, and legacy URL fallback.
- [ ] Implement the release asset route; keep signed manifests, size bounds, Android install and primary/secondary manifest sources.
- [ ] Generate a PCK from the original imported city graphics entries only; keep import remaps and their dependencies together, forbid scripts and project settings, preserve every asset byte.
- [ ] Verify package SHA and size against metadata embedded in the signed bridge APK; stage download, mount only after successful validation and before requesting the main scene; expose progress/error/retry; never start partial world.
- [ ] Recreate exact Godot 4.7.2 and Android toolchain, export, split, align and sign original certificate.
- [ ] Test tampered/truncated pack and interrupted downloads, APK under 100 MiB, original updater delivery in isolated HTTP test, pack mounting on desktop with actual export files, production feature and save migration. Android hardware remains separate.
- [ ] Save source in branch. Publish Release asset and verify delivery before changing main; update signed public manifest and legacy bridge APK together.
