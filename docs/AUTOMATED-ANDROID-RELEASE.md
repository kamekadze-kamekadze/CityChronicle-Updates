# Automated Android release, CityChronicle

The workflow runs only when the dedicated request file `.github/citychronicle-release-request.json` changes on main (or a manually triggered run on main). Normal source changes do not trigger publication. Request schema:
```json
{"mode":"verify","commit":"FULL_CANDIDATE_SHA","version":"0.4.9.1","code":79}
```
Use `verify` to build and sign a test APK without publishing. Set `release` only after the version-specific review and tests are accepted, with an increasing code and a reviewed full candidate SHA from an existing branch. The candidate must not modify trusted CI scripts, manifests, or legacy APK. Source is compiled with Godot 4.7.2, exact checksummed official binaries/templates, Android 36 and JDK21. Production APK feature, ARM64 ELF 16KiB, package/version, prior synthetic save, actual exported startup, key fingerprint, zipalign and signed SHA-256 are checked.

## Security and channel
Build job gets no signing secrets and only read scope. Signing job uses a dedicated environment `citychronicle-production`, allowed branch main only, with encrypted original key and password; it never executes candidate scripts. Only a separate publishing job has write permission, and no signing key. All actions pinned to commit hashes. Published Release is verified byte-for-byte, staged on an independent branch, checked by the previous official updater and only then fast-forwarded to main. The old code-78 update.json and root APK stay intact. Current v2 manifest is replaced only for a verified newer version. No force pushes, no replacement of existing release files. On failure stop and inspect stage; don't bypass checks or recreate an existing public tag.

The runner performs reproducible software/Android packaging tests, not physical phone performance tests. The owner still tests physical FPS/GPU on Android. A developer reviews visual and gameplay changes before issuing a release request.

Verification mode also creates a uniquely named disposable **draft** Release, uploads a harmless text marker, compares downloaded bytes, then deletes only that confirmed draft. This proves the job-scoped release permission without publishing an update or modifying either manifest. The signed APK from verification is not uploaded to a public release.
