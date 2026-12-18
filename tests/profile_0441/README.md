# Windowed street/apartment character check

Run with Bash, Xorg dummy driver, xauth and Godot 4.7.2 on an isolated graphical test host:

```sh
PROFILE_DISPLAY_NUM=91 PROFILE_OUT=/tmp tests/profile_0441/run.sh . 435cccd /absolute/path/to/godot
PROFILE_DISPLAY_NUM=92 PROFILE_OUT=/tmp tests/profile_0441/run.sh . WORKTREE /absolute/path/to/godot
```

Use one run at a time and an unused display. The runner archives the requested revision (or copies the current source tree), redirects all XDG state to a newly created folder, and uses an authenticated disposable X server. Hardware and Android performance are not represented: software llvmpipe runs in a Compatibility window at 960×540. FPS is wall-clock; p95 is the nearest-rank p95 frame interval from each short sample, not game simulation delta. Draw calls are averaged over rendered-frame samples; memory is peak Godot static allocations observed in the sample, not RSS or VRAM. Animator counts are the sampled peak number of playing AnimationPlayer nodes globally and for the avatar.

The fixture opens the same solo avatar and apartment 1 with no tutorial, screenshots the street and room, then performs rest and mop using the actual apartment animation entrypoint. It restarts each action from the same known walkable location to separate animation checks from old post-action path behavior. The action checks are not a full simulation of input gestures or transaction side effects. Logs are in run.log; screenshots are in the synthetic user data subfolder. The cloud renderer can emit its known shader-cache warning even when rendered screenshots and synthetic saves are written successfully.
