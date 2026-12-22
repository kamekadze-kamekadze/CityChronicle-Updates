extends RefCounted
## The single candidate activation is an explicit opt-in during testing.
## Android exporters can set custom feature city_graphics_049_candidate
## only for a controlled candidate build. Public export remains gated.
## Individual development flags remain usable for reproducible A/B tests.
const CANDIDATE_ARG="--city-graphics-candidate-049"
const CANDIDATE_FEATURE="city_graphics_049_candidate"
static func active()->bool:
	return OS.has_feature(CANDIDATE_FEATURE) or CANDIDATE_ARG in OS.get_cmdline_user_args()
static func enabled(individual:String)->bool:
	return active() or individual in OS.get_cmdline_user_args()
