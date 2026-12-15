extends Control
var floors = 3
var target = 1
var level = 1.0
signal reached(floor_no)

func _process(dt):
	if level == target: return
	level = move_toward(level, target, dt * 1.3)
	queue_redraw()
	if level == target: reached.emit(target)

func _draw():
	var font = ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, 500, 380), Color("203e50"))
	for i in range(floors):
		var y = 362 - i * 72
		var x = 70 if i % 2 == 0 else 390
		draw_rect(Rect2(20, y, 460, 5), Color("a4bcb9"))
		draw_rect(Rect2(x, y - 57, 41, 57), Color("bd7750"))
		draw_circle(Vector2(x + 33, y - 25), 3, Color("ffde90"))
		draw_string(font, Vector2(x + 9, y - 30), str(i + 1), 0, -1, 19, Color.WHITE)
		if i + 1 < floors:
			for j in range(12):
				var sx = 129 + 20 * (j if i % 2 == 0 else 11 - j)
				draw_rect(Rect2(sx, y - 6 * (j + 1), 21, 6), Color("f3ddac"))
	var step = level - 1
	var f = floori(step)
	var t = step - f
	var px = lerpf(123, 377, t if f % 2 == 0 else 1 - t)
	var foot = Vector2(px, 362 - 72 * step)
	var stride = sin(step * PI * 12) * 6
	for side in [-1, 1]: draw_line(foot - Vector2(0, 14), foot + Vector2(side * stride, 0), Color("8dd0d2"), 5)
	draw_line(foot - Vector2(0, 14), foot - Vector2(0, 28), Color("fe9563"), 12)
	draw_circle(foot - Vector2(0, 38), 8, Color("ffdcaf"))
