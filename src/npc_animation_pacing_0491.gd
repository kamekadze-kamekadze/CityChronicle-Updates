extends RefCounted
## Presentation-only pacing. Accumulate elapsed time for stable remote
## rig clips; never slow the game clock or motion. Changes in clip/ratio
## flush the previous sample before changing animation state.
const FAR_PERIOD := 1.0 / 30.0
var pending := 0.0
var evaluations := 0

func reset() -> void:
	pending = 0.0

func flush(player: AnimationPlayer) -> void:
	if pending <= 0.0: return
	player.advance(pending)
	pending = 0.0
	evaluations += 1

func advance(player: AnimationPlayer, step: float, far: bool) -> void:
	pending += step
	if not far or pending >= FAR_PERIOD - 0.000001:
		flush(player)
