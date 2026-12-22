extends RefCounted
## Read-only view of the existing style/outfit IDs. No save or wire fields.
const Life = preload("res://life.gd")
const Fashion = preload("res://fashion.gd")
const Workwear = preload("res://professional_clothing.gd")
const DEFAULT_PALETTE = ["ef774e", "36aaab", "805fb4"]

static func years(player: Dictionary, minute: int) -> int:
	var born = player.get("born")
	if not player.has("age") and (born is int or (born is float and is_finite(born))):
		return clampi(int((float(minute) - float(born)) / 1440.0), 0, 120)
	var current = player.get("age", 24)
	var since = player.get("since", minute)
	var base := int(current) if current is int or (current is float and is_finite(current)) else 24
	var start := int(since) if since is int or (since is float and is_finite(since)) else minute
	return clampi(base, 0, 120) + clampi(int((float(minute) - float(start)) / 1440.0), 0, 120)

static func band(age: int) -> int:
	if age < 13: return 0
	if age < 19: return 1
	if age >= 60: return 3
	return 2

static func body_scale(raw) -> Vector3:
	var style: Array = Life.safe_style(raw)
	var base := Vector3(0.91, 0.96, 0.91) if style[0] == 1 else Vector3.ONE
	return base * ([Vector3.ONE, Vector3(0.89, 1.08, 0.94), Vector3(1.13, 1, 1.1)][style[4]] as Vector3)

static func decode(look, raw, palette: Array = DEFAULT_PALETTE, age: int = 24) -> Dictionary:
	if palette.is_empty(): palette = DEFAULT_PALETTE
	var style: Array = Life.safe_style(raw)
	var group := band(age)
	var fit: int = style[6]
	var outfit: int = Fashion.code(style)
	var hair := Color(Life.HAIR[style[2]])
	if group == 3: hair = hair.lerp(Color("b6ada6"), 0.68)
	var top: String = [palette[Life.safe_index(look, palette.size())], "47b99d", "ab415e", "45539c"][fit]
	var shoes: String = ["342f32", "fff6ed", "673e27", "f1b550"][fit]
	var hat: int = Fashion.slot(outfit, 3)
	return {
		"style": style, "band": group, "sex": style[0], "hair_shape": style[1], "build": style[4], "face": style[5],
		"outfit": outfit, "hat": hat, "top_shape": Fashion.slot(outfit, 0), "pants_shape": Fashion.slot(outfit, 1),
		"shoe_shape": Fashion.slot(outfit, 2), "scale": [Vector3(0.72, 0.68, 0.74), Vector3(0.9, 0.9, 0.9), Vector3.ONE, Vector3(1, 0.97, 1)][group],
		"skin": Color(Life.SKIN[style[3]]), "hair": hair, "top": Color(Fashion.tint(outfit, 0, top)),
		"eyes": Color(["604139", "618486", "4d674c", "453833"][(int(style[2]) + 3 * int(style[3])) % 4]),
		"pants": Color(Fashion.tint(outfit, 1, "26394a")), "shoes": Color(Fashion.tint(outfit, 2, shoes)),
		"hat_color": Color(Fashion.tint(outfit, 3, top)),
	}

static func level(mode: String, distance: float, shadows: int = 1) -> int:
	var quality: String = mode if mode != "custom" else ["low", "medium", "high"][clampi(shadows, 0, 2)]
	if quality in ["minimum", "low"]: return 1 if distance < 8.0 else 2
	if quality in ["high", "ultra", "extreme"]: return 0 if distance < 14.0 else (1 if distance < 24.0 else 2)
	return 0 if distance < 9.0 else (1 if distance < 17.0 else 2)

## Uniform is cosmetic and never written over style or purchased wardrobe.
static func work_clothes(appearance: Dictionary, role: String):
	var outfit: Array = Workwear.OUTFITS.get(role, [])
	if outfit.is_empty(): return
	appearance.top = Color(outfit[2])
	appearance.top_shape = 0
	appearance.pants = Color(outfit[3])
	appearance.shoes = Color(outfit[4])
	appearance.uniform = role
