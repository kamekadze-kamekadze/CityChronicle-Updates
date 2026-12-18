# CityChronicle 0.4.0 save recovery implementation plan

**Baseline:** released 0.3.9 at 81feabe. **Scope:** extend the JSON snapshot and fixed slot layout; no database, world reset, balance change, protocol replacement or publication. Use isolated synthetic profiles.

1. Pin corrupt v1/v2, interrupted commit and legacy migration behavior in Host regression tests. Keep legacy checks compatible; read the candidate after writing and verify exact bytes and checksum. Preserve exact legacy bytes independently before the first migration commit. Separate disk schema from app version.
2. Add pre-replacement known-good snapshot, six existing rotating slots and existing undo. Protect unknown/newer formats and damaged bytes; bound storage without silently purging damaged originals.
3. Keep financial effects and sequence watermarks in one snapshot; restore a new epoch and reject stale network commands without interfering with ordinary reconnect. Local Host remains authoritative.
4. Expose readable states and warnings in the existing Android-friendly backups menu. Introduce shared defensive price loader; retain defaults from released balance.
5. Run synthetic legacy/large world, interruption, financial, LAN and relay regressions, package a test APK and measure what the execution environment allows. Keep changes on the working branch and leave main/release untouched.
