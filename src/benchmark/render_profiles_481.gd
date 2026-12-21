extends RefCounted
const LABELS := ["Минимальный", "Низкий", "Средний", "Высокий", "Ультра", "Экстремальный"]
const NAMES := ["textures", "detail", "shadow_map", "shadow_distance", "lights", "reflection", "aa", "ao", "post", "scale", "far", "cap"]
const TITLES := ["Текстуры дороги · px", "Детали геометрии", "Атлас солнца · px", "Тени · м", "Местные источники", "Съёмка отражений", "MSAA", "SSAO", "Свечение", "3D · %", "Дальность · м", "Лимит кадров"]
const OPTIONS := [
	[512, 1024, 2048, 4096], [0, 1, 2], [512, 1024, 2048, 4096], [20, 40, 65, 95, 120],
	[0, 2, 4, 8, 16], [0, 1], [0, 1, 2], [0, 1], [0, 1],
	[55, 65, 75, 85, 100], [35, 52, 65, 85, 105, 140], [30, 60, 90, 120],
]
const TIERS := [
	[512,0,512,20,0,0,0,0,0,55,35,30],
	[512,0,1024,40,2,0,0,0,0,65,52,30],
	[1024,1,1024,65,4,0,0,0,0,75,65,60],
	[1024,1,2048,65,4,0,1,0,0,85,85,60],
	[2048,2,2048,95,8,1,1,0,1,100,105,60],
	[4096,2,4096,120,16,1,2,1,1,100,140,60],
]
static func defaults(level: int) -> Dictionary:
	var values := {}
	# The high preset has 95m shadow reach; align every default with the controls.
	var row: Array = TIERS[clampi(level, 0, TIERS.size()-1)]
	for i in range(NAMES.size()): values[NAMES[i]] = row[i]
	return values

static func allowed(key: String, renderer: String) -> bool:
	return (key != "ao" or renderer in ["gl_compatibility", "forward_plus"]) and renderer in ["gl_compatibility", "mobile", "forward_plus"]

static func label(key: String, v: int) -> String:
	if key in ["ao","post","reflection"]: return "Вкл." if v else "Выкл."
	if key == "detail": return ["Дальние детали скрыты", "Часть деталей", "Все детали"][v]
	if key == "aa": return ["Выкл.", "2×", "4×"][v]
	return str(v)
