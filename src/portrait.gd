extends Control
const Fashion = preload("res://fashion.gd")
const Appearance = preload("res://character_appearance.gd")
var skin = Color("efba8f")
var hair = Color("49332e")
var shirt = Color("ef774e")
var eyes = Color("604139")
var style = 0
var face = 0
var happy = true
var outfit = 0
var age_band := 2
var last_key := ""
func configure(p, colors, minute: int = 0):
	var result := Appearance.decode(p.get("look"), p.get("style"), colors, Appearance.years(p, minute))
	var mood: bool = p.get("energy", 80) > 25 and p.get("hunger", 0) < 85 and p.get("social", 60) > 25
	var key := str([result.style, result.top, result.band, mood])
	if key == last_key: return
	last_key = key
	skin = result.skin
	hair = result.hair
	style = result.hair_shape
	face = result.face
	outfit = result.outfit
	shirt = result.top
	eyes = result.eyes
	age_band = result.band
	happy = mood
	queue_redraw()

func _draw():
	var c = Vector2(30, 28)
	draw_circle(c, 27, Color("61dfbc"))
	draw_circle(c, 24, Color("183641"))
	draw_circle(c + Vector2(0, 13), 11, shirt)
	draw_arc(c + Vector2(0, 15), 8, PI + 0.38, TAU - 0.38, 18, shirt.lightened(0.23), 1.2, true)
	if style == 1: draw_rect(Rect2(14, 17, 32, 23), hair)
	if style == 2: draw_circle(Vector2(30, 11), 8, hair)
	draw_circle(c + Vector2(0, -5), 14, hair)
	draw_set_transform(c + Vector2(0, -1), 0, Vector2(0.90 if age_band == 0 else 0.84, 1.0))
	draw_circle(Vector2.ZERO, 13.0, skin)
	draw_set_transform(Vector2.ZERO)
	draw_arc(c + Vector2(0, -3), 11, PI, 2 * PI, 20, hair, 5, true)
	for x in [-5, 5]:
		draw_line(c + Vector2(x - 2.5, -4), c + Vector2(x + 2.5, -5), hair.darkened(0.16), 1.35, true)
		draw_circle(c + Vector2(x, -1), 2.15, Color("fff8e9"))
		draw_circle(c + Vector2(x, -0.85), 1.48, eyes)
		draw_circle(c + Vector2(x - 0.35, -1.35), 0.50, Color.WHITE)
	draw_line(c + Vector2(0.7, -1), c + Vector2(1.4, 3), skin.darkened(0.28), 1.0, true)
	if age_band == 3:
		for x in [-7, 7]: draw_line(c + Vector2(x - 1.5, 3), c + Vector2(x + 1.5, 3), skin.darkened(0.21), 1, true)
	for x in [-5, 5]:
		if face == 1: draw_arc(c + Vector2(x, -1), 4, 0, TAU, 18, Color("354452"), 1.5, true)
		if face == 2: draw_circle(c + Vector2(x, 2), 2, Color("e48a76"))
	if happy: draw_arc(c + Vector2(0, 1), 5, 0.6, 2.54, 12, Color("964938"), 1.6, true)
	else: draw_arc(c + Vector2(0, 9), 4, PI + 0.45, TAU - 0.45, 12, Color("964938"), 1.6, true)
	var hat = Fashion.slot(outfit, 3)
	if hat:
		var color = Color(Fashion.tint(outfit, 3, ""))
		draw_arc(c + Vector2(0, -7), 9, PI, TAU, 22, color, 11, true)
		draw_line(Vector2(11 if hat == 3 else 16, 20), Vector2(44 if hat == 2 else 49, 20), color, 4, true)
		if hat == 2: draw_circle(Vector2(30, 6), 3, Color.WHITE)
