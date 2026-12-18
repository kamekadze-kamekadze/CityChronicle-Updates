extends Control
const Fashion = preload("res://fashion.gd")
const Life = preload("res://life.gd")
var skin = Color("efba8f")
var hair = Color("49332e")
var shirt = Color("ef774e")
var style = 0
var face = 0
var happy = true
var outfit = 0
func configure(p, colors):
	var appearance = Life.safe_style(p.get("style"))
	skin = Color(Life.SKIN[int(appearance[3])])
	hair = Color(Life.HAIR[int(appearance[2])])
	style = int(appearance[1])
	face = appearance[5]
	var fit = appearance[6]
	shirt = Color([colors[Life.safe_index(p.get("look"), colors.size())], "47b99d", "ab415e", "45539c"][fit])
	outfit = Fashion.code(appearance)
	shirt = Color(Fashion.tint(outfit, 0, shirt.to_html(false)))
	happy = p.get("energy", 80) > 25 and p.get("hunger", 0) < 85 and p.get("social", 60) > 25
	queue_redraw()

func _draw():
	var c = Vector2(30, 28)
	draw_circle(c, 27, Color("61dfbc"))
	draw_circle(c, 24, Color("183641"))
	draw_circle(c + Vector2(0, 13), 11, shirt)
	if style == 1: draw_rect(Rect2(14, 17, 32, 23), hair)
	if style == 2: draw_circle(Vector2(30, 11), 8, hair)
	draw_circle(c + Vector2(0, -5), 14, hair)
	draw_circle(c + Vector2(0, -1), 12, skin)
	draw_arc(c + Vector2(0, -3), 11, PI, 2 * PI, 20, hair, 5, true)
	for x in [-5, 5]: draw_circle(c + Vector2(x, -1), 1.6, Color("282332"))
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
