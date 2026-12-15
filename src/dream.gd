extends RefCounted
const KEYS = ["counter", "drawer", "oven", "micro", "hood", "kettle", "office", "pc", "art", "plant", "mirror", "bath", "basin", "pendant", "switcher", "vacuum", "vase", "runner"]
static func dirt(p): return int(p.get("dust", {}).get(str(int(p.room)), 0))
static func soil(p, value):
	if not p.has("dust"): p.dust = {}
	p.dust[str(int(p.room))] = value

static func clean(p):
	if dirt(p) == 0: return "Пол чистый"
	soil(p, 0)
	p.comfort = 100
	p.energy = maxi(0, p.energy - 3)
	return "Пол вымыт"

static func use(p, key, prices):
	match key:
		"oven", "pasta":
			if p.stock >= 6: return "Холодильник полон"
			if p.cash < prices.soup: return "Недостаточно денег"
			p.cash -= prices.soup
			p.stock += 1
			p.hunger = maxi(0, p.get("hunger", 0) - (32 if key == "oven" else 28))
			return "Картофель запечён" if key == "oven" else "Паста готова"
		"micro":
			if p.stock < 1: return "Нет готовых порций"
			p.stock -= 1
			p.hunger = maxi(0, p.get("hunger", 0) - 45)
			return "Горячий обед • осталось %d" % p.stock
		"pendant", "switcher":
			p.light = not p.get("light", false)
			p.dim = false
			return "Свет включён" if p.light else "Свет выключен"
		"pc", "art": p.fun = mini(100, p.fun + (40 if key == "pc" else 15))
		"bath", "basin", "mirror": p.clean = mini(100, p.clean + {"bath": 100, "basin": 35, "mirror": 10}[key])
		"kettle", "office": p.energy = mini(100, p.energy + 20)
		"counter": p.comfort = mini(100, p.comfort + 5)
		_: p.comfort = mini(100, p.comfort + 20)
	return {"drawer": "Приборы на месте", "plant": "Фикус полит", "art": "Картина радует глаз", "bath": "Ванна освежила", "vase": "Свежий букет", "office": "Спина отдохнула", "pc": "Игра закончена", "mirror": "Причёска в порядке", "hood": "Кухня проветрена", "counter": "Овощи нарезаны", "kettle": "Чай готов", "basin": "Вы умылись", "runner": "Дорожка чистая", "vacuum": "Пыль собрана"}.get(key, "Готово")

static func draw(f, k, i, size, lit):
	var m = preload("res://styles.gd").new()
	m.f = f
	m.i = i
	m.s = size
	m.frame = m.FRAME[i] if i else "e8e3d6"
	m.wood = m.WOOD[i] if i else "ba7851"
	var w = m.wood
	var a = m.frame
	var c = m.FABRIC[i] if i else "5177a5"
	var dark = "223140"
	var cream = "faf3df"
	if k in ["counter", "drawer", "oven", "micro", "hood", "kettle", "basin"]:
		m.part(0, 0.43, 0, 0.96, 0.84, 0.92, w)
		m.part(0, 0.89, 0, 1, 0.08, 1, a)
		var rows = 3 if k == "drawer" else 1
		for j in range(rows):
			m.part(0, 0.44 + j * 0.76 / rows - 0.38 + 0.38 / rows, 0.47, 0.92, 0.76 / rows - 0.025, 0.045, c)
			m.part(0, 0.76 - j * 0.76 / rows, 0.51, 0.28, 0.034, 0.06, a)
	match k:
		"counter":
			m.part(0, 0.956, 0, 0.68, 0.04, 0.59, w)
			for j in range(3): m.part(0.17 * j - 0.17, 1, 0, 0.12, 0.08, 0.24, "85b24b", true)
		"oven", "micro":
			var y = 0.43 if k == "oven" else 1.19
			m.part(0, y, 0.1, 0.91, 0.73 if k == "oven" else 0.52, 0.86, a)
			m.part( - 0.065, y, 0.55, 0.67, 0.39, 0.04, dark)
			m.part( - 0.065, y, 0.58, 0.53, 0.26, 0.02, "455d71")
			for h in [ - 0.09, 0.09]: m.part(0.36, y + h, 0.59, 0.09, 0.08, 0.07, c)
			m.part( - 0.065, y + 0.14, 0.61, 0.57, 0.035, 0.045, a)
		"hood":
			m.part(0, 2.08, - 0.28, 0.45, 0.66, 0.38, a)
			m.part(0, 1.71, - 0.04, 0.99, 0.15, 0.85, dark)
			m.part(0, 1.63, - 0.04, 0.82, 0.035, 0.66, c)
		"kettle":
			m.part(0, 1.13, 0, 0.44, 0.4, 0.56, a, true)
			m.part(0, 1.35, 0, 0.32, 0.06, 0.4, dark, true)
			m.part(0.23, 1.16, 0, 0.12, 0.25, 0.1, c)
			m.part( - 0.22, 1.22, 0, 0.14, 0.16, 0.14, dark).rotation.z = 0.6
		"office":
			m.feet(0.45)
			m.part(0, 0.53, 0, 0.93, 0.16, 0.89, c)
			m.part(0, 1, - 0.38, 0.87, 0.95, 0.17, c).rotation.x = - 0.12
			for x in [ - 0.45, 0.45]: m.part(x, 0.73, 0, 0.09, 0.34, 0.68, a)
		"pc":
			m.feet(0.77)
			m.part(0, 0.8, 0, 1, 0.08, 1, w)
			m.part(0, 1, - 0.25, 0.09, 0.35, 0.1, a)
			m.part(0, 1.32, - 0.26, 0.71, 0.57, 0.09, dark)
			m.part(0, 1.32, - 0.2, 0.67, 0.51, 0.03, c)
			for j in range(3): m.part( - 0.18, 1.46 - j * 0.09, - 0.17, 0.21 - j * 0.04, 0.027, 0.01, cream)
			m.part(0, 0.86, 0.21, 0.48, 0.045, 0.26, dark)
		"mirror", "art":
			m.part(0, 0.06, 0, 0.95, 0.12, 0.94, w)
			m.part(0, 1, 0, 0.99, 1.88, 0.24, a)
			m.part(0, 1, 0.16, 0.84, 1.71, 0.1, "afd6e6" if k == "mirror" else c)
			if k == "art":
				m.part(0.19, 1.46, 0.24, 0.23, 0.22, 0.09, "ffce78", true)
				for x in [ - 0.19, 0.12]: m.part(x, 0.85 + x, 0.25, 0.36, 0.45, 0.06, w).rotation.z = 0.65
			else: m.part(0.08, 1.2, 0.23, 0.06, 0.71, 0.05, cream).rotation.z = - 0.4
		"plant", "vase":
			m.part(0, 0.3, 0, 0.68, 0.6, 0.68, c, true)
			m.part(0, 0.59, 0, 0.76, 0.09, 0.76, a, true)
			for j in range(7):
				var ang = j * 2.4
				var y = 0.84 + 0.35 * abs(sin(ang))
				m.part(0.12 * cos(ang), 0.77, 0.12 * sin(ang), 0.03, 0.55, 0.03, "457451")
				var leaf = m.part(0.25 * cos(ang), y, 0.25 * sin(ang), 0.24, 0.54 if k == "plant" else 0.21, 0.24, ("558f50" if j % 2 else "80b953") if k == "plant" else ("f07862" if j % 2 else cream), true)
				leaf.rotation = Vector3(0.65, ang, 0)
		"bath", "basin":
			var h = 0.6 if k == "bath" else 1.04
			m.part(0, h - 0.12, 0, 0.99, 0.24 if k == "basin" else 0.54, 0.98, a)
			m.part(0, h + 0.16 if k == "bath" else h + 0.01, 0, 0.86, 0.04, 0.77, "91dbe3", true)
			m.part(0, h + 0.24, - 0.42, 0.07, 0.42, 0.06, dark)
			m.part(0, h + 0.43, - 0.28, 0.07, 0.055, 0.31, c)
		"pendant":
			m.part(0, 2.24, 0, 0.07, 0.46, 0.07, a)
			for j in range(3 + i):
				var t = TAU * j / (3 + i)
				m.part(0.2 * cos(t), 2, 0.2 * sin(t), 0.52, 0.045, 0.05, w).rotation.y = - t
				m.part(0.37 * cos(t), 1.9, 0.37 * sin(t), 0.26, 0.22, 0.26, "fff9bb" if lit else a, true)
		"switcher":
			m.part(0, 0.67, 0, 0.29, 1.34, 0.32, w)
			m.part(0, 1.3, 0, 0.85, 0.32, 0.56, a)
			m.part(0, 1.3, 0.35, 0.55, 0.21, 0.22, "fff99c" if lit else c).rotation.x = 0.19 if lit else - 0.19
		"vacuum":
			m.part(0, 0.12, 0, 0.96, 0.21, 0.96, dark, true)
			m.part(0, 0.24, 0, 0.91, 0.04, 0.91, a, true)
			m.part(0, 0.28, - 0.21, 0.24, 0.08, 0.24, c, true)
		"runner":
			m.part(0, 0.035, 0, 1, 0.03, 1, c)
			for z in [ - 0.41, 0.41]: m.part(0, 0.055, z, 0.96, 0.008, 0.04, a)
			for j in range(3): m.part(0, 0.056, (j - 1) * 0.26, 0.29, 0.009, 0.16, w).rotation.y = 0.78


static var grain_map
static func grain():
	if grain_map == null:
		var img = Image.create(128, 64, false, Image.FORMAT_RGB8)
		for x in range(128):
			var u = TAU * x / 128
			for y in range(64):
				var v = TAU * y / 64
				var rings = 13 * v + 1.6 * sin(2 * u + sin(v)) + 0.66 * cos(5 * v - u)
				var tone = 0.91 + 0.05 * sin(rings) + 0.03 * sin(2 * rings + sin(3 * u)) + 0.01 * cos(23 * u + 15 * v)
				img.set_pixel(x, y, Color(tone, tone, tone))
		img.generate_mipmaps()
		grain_map = ImageTexture.create_from_image(img)
	return grain_map
