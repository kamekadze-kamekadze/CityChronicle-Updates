# Character gait graphical probe

From the project root, run the modes serially with Godot 4.7.2, a disposable Xorg dummy display, and a fresh synthetic profile:

```sh
PROFILE_DISPLAY_NUM=96 PROFILE_OUT=/tmp tests/profile_0442/run.sh . e6a68ef /abs/path/to/godot motion
PROFILE_DISPLAY_NUM=97 PROFILE_OUT=/tmp tests/profile_0442/run.sh . e6a68ef /abs/path/to/godot world
PROFILE_DISPLAY_NUM=98 PROFILE_OUT=/tmp tests/profile_0442/run.sh . e6a68ef /abs/path/to/godot scale
```

Repeat with the candidate revision or WORKTREE and other unused displays. The benchmark forces software rendering; do not treat its wall-clock FPS, short-sample nearest-rank P95, draw calls, or sampled Godot static memory as Android performance or GPU/OS memory. The scale fixture distributes actors in a grid, so camera and distance-based LOD matter; a requested actor count is not guaranteed to equal the active animator count.

Motion asks the real rig to walk with a fixed camera, fixed actor position and plain background in each of three views. Compare visually and run `python3 tests/profile_0442/pixels.py SYNTHETIC_USER_DIR` (Pillow + NumPy) to quantify changed pixels between rendered frames. This rules out changing camera or actor root translation, but does not replace visual inspection or a gameplay test. World mode instead drives the game's path follower through a turn into a stop, enters apartment 1, and samples the real apartment rest interaction. Log and screenshots are in the emitted QA output directory. Image sequences may be assembled into an externally resampled video/GIF; playback frame rate is not a measurement.
