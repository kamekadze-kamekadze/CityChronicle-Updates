extends RefCounted

const NAMES = ["Классика", "Сканди", "Лофт", "Ретро", "Люкс"]
const RATES = [100, 85, 115, 130, 155]
const WOOD = ["", "dfba87", "976040", "894837", "413446"]
const FRAME = ["", "f1ead9", "283542", "633836", "cc9e59"]
const FABRIC = ["", "87b5b2", "4e697c", "ce6a46", "35534f"]
const LIGHT = ["", "fff4d8", "b2c4ca", "f3c05d", "f7dfbd"]
const DARK = "213343"
var f
var s
var i
var wood
var frame
var fabric
var accent
func part(x, y, z, w, h, d, c, round_shape = false):
	var node = f.game.block(f.stage, Vector3(x * s.x, y, z * s.y), Vector3(w * s.x, h, d * s.y), c, round_shape)
	if round_shape: node.mesh.radial_segments = 20
	return node
func feet(h):
	if i == 3:
		part(0, h * 0.5, 0, 0.16, h, 0.18, frame, true)
		part(0, 0.04, 0, 0.71, 0.08, 0.73, frame, true)
	elif i == 2:
		for x in [ - 0.4, 0.4]:
			for z in [ - 0.39, 0.39]: part(x, h * 0.5, z, 0.05, h, 0.065, frame)
			part(x, 0.035, 0, 0.05, 0.07, 0.83, frame)
	elif i == 4:
		part(0, h * 0.5, 0, 0.87, h, 0.78, wood)
		part(0, 0.05, 0, 0.9, 0.06, 0.81, frame)
	else:
		for x in [ - 0.41, 0.41]:
			for z in [ - 0.38, 0.38]: part(x, h * 0.5, z, 0.055, h, 0.08, wood)
func make(view, key, style, size, lit):
	f = view
	i = style
	s = size
	wood = WOOD[i]
	frame = FRAME[i]
	fabric = FABRIC[i]
	accent = LIGHT[i]
	match key:
		"bed":
			feet(0.24)
			part(0, 0.37, 0, 0.98, 0.28, 0.96, wood)
			part(0, 0.62, 0, 0.96, 0.24, 0.91, "fff5df")
			part(0, 0.79, 0.15, 0.97, 0.16, 0.66, fabric)
			part(0, 0.89, 0.32, 0.98, 0.05, 0.16, accent)
			for side in [-1, 1]: part(side * 0.22, 0.84, - 0.32, 0.4, 0.17, 0.19, "fff9ef")
			if i == 4:
				for side in [-1, 1]:
					for z in [ - 0.47, 0.47]: part(side * 0.48, 1.13, z, 0.025, 2.26, 0.025, frame)
					part(side * 0.48, 2.23, 0, 0.025, 0.06, 0.96, frame)
					part(0, 2.23, side * 0.47, 0.98, 0.06, 0.025, frame)
			for j in range([0, 6, 2, 3, 7][i]):
				var count = [0, 6, 2, 3, 7][i]
				var x = (j + 0.5) / count - 0.5
				var h = [0, 1.05, 1.25, 1.52 - 0.75 * abs(x), 1.68][i]
				part(x, h * 0.5, - 0.47, 0.96 / count, h, 0.05, frame if i < 3 else fabric)
			if i == 2: part(0, 1.26, - 0.47, 1, 0.07, 0.06, wood)
		"chair", "bench", "sofa", "pouf":
			feet(0.28)
			var circular = key == "pouf" and i in [1, 3, 4]
			part(0, 0.34, 0, 0.97, 0.14, 0.94, wood, circular)
			part(0, 0.44, 0, 0.98, 0.1, 0.95, frame, circular)
			var seats = ([0, 2, 3, 2, 4][i] if key == "sofa" else 1)
			for j in range(seats):
				var x = (j + 0.5) / seats - 0.5
				part(x, 0.54, 0.015, 0.96 / seats, 0.17, 0.95, fabric, circular)
				if key in ["sofa", "chair"] or (key == "bench" and i in [3, 4]):
					var h = [0, 0.54, 0.42, 0.79, 0.68][i]
					part(x, 0.61 + h * 0.5, - 0.37, 0.95 / seats, h, 0.18, fabric).rotation.x = - 0.09
					if i >= 3: part(x, 0.88, - 0.26, 0.18 / seats, 0.08, 0.035, accent)
			if key in ["sofa", "chair"]:
				for x in [ - 0.44, 0.44]:
					part(x, 0.68, 0, 0.105, 0.36, 0.9, frame if i == 2 else fabric)
					if i != 2: part(x * 0.78, 0.8, - 0.12, 0.16, 0.37, 0.26, accent).rotation.z = x * 0.5
			if key == "bench" and i == 1:
				for j in range(6): part(0, 0.64, - 0.39 + j * 0.15, 0.98, 0.04, 0.11, wood)
			if key == "pouf":
				if i == 4:
					for j in range(5): part(0.24 * cos(j * TAU / 5), 0.635, 0.24 * sin(j * TAU / 5), 0.08, 0.03, 0.08, frame, true)
				else: part(0, 0.64, 0, 0.25, 0.035, 0.25, accent, circular)
		"table", "low", "desk":
			var h = 0.47 if key == "low" else 0.79
			feet(h)
			var oval = i == 3 and key != "desk"
			part(0, h, 0, 0.99, 0.09, 0.99, wood, oval)
			if i == 4: part(0, h + 0.06, 0, 0.99, 0.05, 0.99, accent)
			if i == 2: part(0, h * 0.4, 0, 0.81, 0.055, 0.61, wood)
			if key == "desk":
				for side in ([-1, 1] if i == 4 else [0]):
					var w = 0.42 if i == 4 else 0.58
					part(0.225 * side, 1.08, - 0.22, 0.04, 0.55, 0.09, frame)
					part(0.225 * side, 1.39, - 0.22, w, 0.63, 0.09, DARK)
					part(0.225 * side, 1.39, - 0.16, w - 0.03, 0.55, 0.02, fabric)
				part(0, 0.9, 0.19, 0.42, 0.05, 0.22, frame)
				if i == 3: part(0.37, 1, 0, 0.13, 0.23, 0.22, accent, true)
			else:
				part(0, h + 0.15, 0, 0.23, 0.18, 0.35, frame, true)
				for j in range(3): part((j - 1) * 0.06, h + 0.29, 0, 0.065, 0.17, 0.08, accent if j == 1 else fabric, true)
		"shelf", "night", "chest", "linen", "tv", "coffee", "sink":
			var height = {"shelf": 1.86, "night": 0.65, "chest": 1.08, "linen": 1.89, "tv": 0.67, "coffee": 0.81, "sink": 0.84}[key]
			feet(0.16)
			part(0, height * 0.5 + 0.08, - 0.09, 0.96, height - 0.16, 0.78, wood)
			part(0, height, 0, 0.99, 0.07, 0.96, accent if i == 4 else frame)
			var rows = ([0, 3, 4, 3, 5][i] if height > 1.5 else [0, 2, 1, 3, 2][i])
			var step = (height - 0.18) / rows
			for j in range(rows):
				var y = 0.16 + step * j
				if key == "shelf" or (key == "linen" and j == rows - 1):
					part(0, y, 0.31, 0.97, 0.04, 0.34, frame)
					for m in range(4):
						var ht = step * (0.54 + 0.08 * ((m + j) % 4))
						part( - 0.34 + m * 0.19, y + 0.02 + ht * 0.5, 0.36, 0.15, ht, 0.19, [fabric, accent, "c07c55", "6c9a90"][(m + j + i) % 4])
				else:
					var cols = 2 if i in [2, 4] else 1
					for col in range(cols):
						var x = ((col + 0.5) / cols - 0.5) * 0.94
						part(x, y + step * 0.5, 0.36, 0.91 / cols, step - 0.025, 0.12, fabric if i != 1 else frame)
						part(x, y + step * 0.6, 0.45, 0.13 / cols, 0.04, 0.045, frame if i != 1 else wood)
			if key == "tv":
				part(0, 1, - 0.1, 0.14, 0.56, 0.14, frame)
				part(0, 1.34, - 0.1, 1, 0.83, 0.19, frame)
				part(0, 1.34, 0.01, 0.89, 0.71, 0.05, DARK)
				part(0, 1.36, 0.045, 0.82, 0.59, 0.03, fabric)
				if i == 3:
					for x in [ - 0.13, 0.13]: part(x, 1.89, - 0.09, 0.02, 0.38, 0.03, frame).rotation.z = - x * 4
			if key == "coffee":
				part(0, 1.12, - 0.15, 0.72, 0.62, 0.53, fabric)
				part(0, 1.4, 0.04, 0.72, 0.2, 0.55, frame)
				for x in ([ - 0.16, 0.16] if i >= 3 else [0]):
					part(x, 1.24, 0.2, 0.06, 0.14, 0.07, DARK)
					part(x, 0.99, 0.22, 0.2, 0.23, 0.24, accent, true)
			if key == "sink":
				part(0, 0.94, 0.06, 0.73, 0.14, 0.6, "e6f2ec", i != 2)
				part(0, 1.016, 0.06, 0.59, 0.02, 0.49, "79a4ad", i != 2)
				part(0, 1.14, - 0.34, 0.055, 0.53, 0.065, frame)
				part(0, 1.4, - 0.19, 0.055, 0.05, 0.37, frame)
		"rug", "mat":
			var oval = i == 3
			part(0, 0.032, 0, 1, 0.015, 1, fabric, oval)
			part(0, 0.043, 0, 0.92, 0.009, 0.92, accent, oval)
			part(0, 0.05, 0, 0.86, 0.008, 0.86, wood if i == 2 else fabric, oval)
			if oval: part(0, 0.059, 0, 0.5, 0.006, 0.5, accent, true)
			elif i == 4:
				for x in [ - 0.23, 0, 0.23]: part(x, 0.06, 0, 0.15, 0.006, 0.15, frame).rotation.y = PI / 4
			else:
				for j in range(5): part(0, 0.06, - 0.32 + j * 0.16, 0.81, 0.006, 0.045 if i == 1 else 0.09, accent if i == 1 else frame)
		"lamp":
			part(0, 0.075, 0, 0.83, 0.15, 0.83, frame, true)
			for x in ([ - 0.22, 0.22] if i == 2 else [0]): part(x, 0.88, 0, 0.075, 1.61, 0.075, wood, true)
			for j in range(3 if i == 4 else 1):
				var y = 1.68 - j * 0.27
				var w = 0.86 if i != 4 else 0.46
				part(0, y, 0, w, 0.5 if i != 4 else 0.22, w, "fff5a4" if lit else fabric, i != 2)
				part(0, y + 0.08, 0, w + 0.03, 0.035, w + 0.03, accent, i != 2)
			if lit: f.glow(Vector3(0, 1.96, 0), 4.8, 0.85 if f.game.me.get("dim", false) else 3.0)
		"fridge", "washer", "stove":
			var h = 1.98 if key == "fridge" else 1.02
			part(0, h * 0.5, 0, 0.95, h, 0.85, frame)
			part(0, h * 0.5, 0.438, 0.91, h - 0.09, 0.055, fabric)
			if key == "fridge":
				if i == 4: part(0, h * 0.5, 0.47, 0.025, h, 0.025, frame)
				else: part(0, [0, 0.6, 1.45, 1.15][i], 0.47, 0.92, 0.045, 0.03, frame)
				for x in ([ - 0.07, 0.07] if i == 4 else [ - 0.36]): part(x, 1.12, 0.48, 0.04, 0.46, 0.04, accent)
			elif key == "washer":
				if i == 1: part(0, h + 0.022, 0, 0.73, 0.04, 0.64, DARK)
				else:
					for j in range(3):
						var drum = part(0, 0.46, 0.47 + j * 0.012, 0.7 - j * 0.12, 0.02, 0.69 - j * 0.12, [accent, DARK, "618694"][j], true)
						drum.rotation.x = PI / 2
				part(0, 0.89, 0.47, 0.76, 0.1, 0.04, DARK)
			else:
				part(0, 0.47, 0.47, 0.75, 0.48, 0.03, DARK)
				part(0, 0.8, 0.48, 0.7, 0.05, 0.04, accent)
				part(0, h + 0.02, 0, 0.97, 0.055, 0.88, DARK)
				for x in [ - 0.22, 0.22]:
					for z in [ - 0.2, 0.2]: part(x, h + 0.055, z, 0.29, 0.02, 0.29, accent if i == 3 else fabric, true)
			for j in range(i): part(0.34 - 0.13 * j, 0.91, 0.49, 0.07, 0.052, 0.02, accent)
		"shower":
			part(0, 0.14, 0, 0.98, 0.28, 0.98, accent, i == 3)
			part(0, 1.22, - 0.45, 0.94, 2.12, 0.07, fabric)
			for x in [ - 0.45, 0.45]:
				for z in [ - 0.45, 0.45]: part(x, 1.19, z, 0.04, 2.3, 0.04, frame)
			part(0, 2.34, 0, 0.98, 0.08, 0.98, frame, i == 3)
			part(0, 1.56, - 0.35, 0.04, 1.35, 0.04, frame)
			part(0, 2.19, - 0.2, 0.33, 0.06, 0.4, accent, true)
			for j in range(i): part(0, 0.48 + j * 0.38, - 0.405, 0.91, 0.06, 0.05, accent)
		"wc":
			part(0, 0.24, 0, 0.72, 0.48, 0.66, frame, i != 2)
			part(0, 0.55, 0.07, 0.94, 0.25, 0.81, accent, i != 2)
			part(0, 0.69, 0.07, 0.88, 0.06, 0.76, fabric, i != 2)
			part(0, 0.731, 0.07, 0.62, 0.028, 0.54, "bce2eb", i != 2)
			part(0, 0.82, - 0.38, 0.92, 0.66, 0.21, frame)
			part(0, 1.17, - 0.38, 0.26, 0.05, 0.1, accent)
