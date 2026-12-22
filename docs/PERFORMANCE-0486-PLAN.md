# CityChronicle 0.4.8.6 — Universal Performance Report PRO
Base public 0.4.8.5/76, commit 3b8ea35, Android ARM64, same package and original certificate. Scope: diagnosis only.
- [ ] Preserve current PerformanceMonitor and session journal. Export immutable snapshot on a single low-priority worker; support current, last recovered, timed and historical sessions. Atomic internal file and metadata; validate embedded JSON and count. Internal rotation independent of the world and public files.
- [ ] Offline UTF-8 HTML, complete safe JSON, graphs/sections with missing-data explanations, truthful aggregates and event windows, safe escaping. Tests for 10s/1/5/15/30/60min, injected strings, missing values.
- [ ] Android Downloads via MediaStore on supported devices, read-back verification, read-only content URI Share/Open; fallback when Android cannot grant access. Do not assert file copied until verified. No broad storage permissions.
- [ ] User interface HTML only: generate, open, save, share, history, actual filename/path/status, no duplicate request.
- [ ] Verify on Godot, test journal/monitor and save recovery, Android package/certificate and updater, report screenshots and measurements (not physical Android). Publish if gates pass.
