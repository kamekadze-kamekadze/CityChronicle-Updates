# Graphical city/apartment comparison

From a Linux cloud environment with Xorg dummy driver, xauth, OpenSSL and Godot 4.7.2, run
`bash tests/profile_041/run.sh . <revision> /absolute/path/to/godot`.
Use an isolated execution environment: this starts a temporary X server on display 86 with a random MIT cookie, uses loopback for its client, and stops the server on exit. Run only one at a time. If display 86 is occupied, select a different unused number with `PROFILE_DISPLAY_NUM=87`.
It exports source at the specified Git revision into a new directory and sets fresh XDG data/config/cache roots. It never reads a real save. Probe collects two six-second windows, confirms the apartment opened, and attempts screenshots. Record renderer string from profile.log; this harness forces software OpenGL (llvmpipe when available), not hardware, Android, or a general device benchmark. Compare only runs of this harness on the same computer and requested resolution. To test genuine device FPS use the same script and configured windowed Godot, without forcing a software OpenGL renderer.
