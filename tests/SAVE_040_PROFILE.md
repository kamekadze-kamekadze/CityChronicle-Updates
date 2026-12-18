# Synthetic save compatibility and sizing

Use Godot 4.7.2 and isolated copies only. The tests refuse to run under the production application name.

- Copy `save_compat_040.gd` to the root of each test project: released 0.3.7 source at `987ec99` (the release tag predates source recovery), 0.3.8 at `2a5f5e7`, 0.3.9 at `81feabe`, and the integration candidate. In these copies only, set application name to `CityChronicle-QA-Upgrade-040`.
- Give each historical version a separate empty XDG_DATA_HOME (or APPDATA/LOCALAPPDATA on Windows). Run `godot --headless --path SOURCE --script res://save_compat_040.gd -- seed 037` (substitute 038 or 039). Then run the same fixture against the candidate copy with `-- check 037`, reusing that version's isolated data directory. This uses the historical game code's serializer and checks owner and guest key, name, appearance selection, cash, sequence, property ownership, and duplicate command handling.
- For sizing, use another fresh data directory and project copy named `CityChronicle-QA-Profile-040`, copy `save_profile_040.gd` to project root, then run `godot --headless --path PROJECT --script res://save_profile_040.gd`. This generates persistent, not simultaneous, players. Report the five-write median and max plus one parse/validate time. Metrics include save serialization and file I/O; they are not device benchmarks and do not measure frame stalls, power-loss durability, or rendering.

Example baseline: Godot 4.7.2 Linux Cloud, 0.3.9. All three historical seed/read pairs passed.

| Persistent records | Serialized bytes | Median save (ms) | Max save (ms) | Parse & validate (ms) |
|---:|---:|---:|---:|---:|
| 100 | 82,411 | 0.943 | 2.232 | 1.565 |
| 500 | 413,211 | 4.989 | 7.674 | 4.869 |
| 1,000 | 826,712 | 10.807 | 12.731 | 12.162 |
