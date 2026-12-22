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

## Engineering report and recovery
For `release` requests commit the reviewed self-contained HTML at
`docs/releases/CityChronicle-VERSION-report.html` in the exact candidate commit
(e.g. `docs/releases/CityChronicle-0.4.9.2-report.html`). It must not include
private data or secret material. The pipeline stages it without executing it,
compares its bytes with the candidate Git blob, attaches it with the APK to the
same Release and verifies anonymous retrieval of both. Missing HTML blocks
publication. The in-game session HTML is independent of this engineering report.

The signed manifest/merge is staged before making the Release public. Both
the raw manifest route and a **deliberately broken primary URL** forcing the
GitHub Contents fallback are separately exercised on staging and main with
fresh data profiles and the previous official updater. Preserve legacy code 78.

If a release job fails after staging, rerun only the failed job while the
original signed artifact still exists (one-day retention). Recovery accepts
only a staged commit with the exact reconstructed tree and both expected
parents, a tag bound to the exact reviewed commit, and both identical
downloaded assets. A completed promotion is checked but not pushed again.
An expired artifact, a changed candidate, missing asset, mismatched APK/report/
manifest, or unrelated main change stops the workflow; inspect the existing
tag, staged commit, and both public manifests. Never replace or resign a
published asset to force a retry. Do not start a new release merely to repair
a partial publication.

## Android file-provider regression (0.4.9.3+)
Godot 4.7.2 standard export overwrites both FileProvider and AndroidX Startup
authorities with the same package.fileprovider string. The release build now
repairs the **unsigned** AXML before signing, changes only Startup authority to
package.androidx-startup, preserves FileProvider and read grants, rejects signed
archives, and verifies unique providers and REQUEST_INSTALL_PACKAGES both before
and after signing. The build tests the actual old public manifest fixture and
runs installer bridge/report-storage contract tests on code 81+. No key,
package, save or security policy changes; previous published APKs are immutable.
