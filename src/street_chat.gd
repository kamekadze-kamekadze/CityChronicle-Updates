extends RefCounted
const R = preload("res://residents.gd")
const NAMES = R.NAMES
const QUESTIONS = ["Как проходит день?", "Куда идёшь?", "Чем увлекаешься?", "Где стоит побывать?"]
const MOOD = ["Взяли меня на работу в кафе! Сегодня первый день.", "День выдался шумный. Хочется посидеть у воды.", "Встретились со старым другом. Теперь улыбаюсь всю дорогу.", "Усталость после смены. Прогулка помогает.", "Отлично! Наконец удалось выбраться из дома."]
const NIGHT = ["Не спится. А ночью город совсем другой.", "Возвращаюсь со второй смены. Скоро домой.", "Люблю ночную тишину. Особенно у реки.", "Смотрю, как в домах гаснут окна."]
const HOBBIES = ["Снимаю на плёнку. Вчера поймал закат на пристани.", "Пеку булочки с корицей. Соседи уже просят рецепт.", "Собираю пластинки. У меня целая полка джаза.", "Бегаю по утрам. Мой рекорд — два круга вокруг озера.", "Рисую старые дома. У каждого свой характер.", "Учусь играть на гитаре. Пока знаю три аккорда."]
const TIPS = ["В Сиреневом сквере есть фонтан. Сходи туда вечером.", "В ателье можно примерить одежду до покупки.", "С вершины видно город. Подъём того стоит!", "В розарии у пристани красиво на закате.", "В кафе «Липа» у Анны можно взять смену.", "У озера хорошо гулять вдвоём."]
const PLANS = ["За свежим хлебом. Пекарня рядом с рынком.", "Хочу заглянуть в галерею. Ищу вдохновение.", "К друзьям в Тихий двор, давно не виделись.", "Гуляю без плана. А ты часто здесь бываешь?"]
static func title(id):
	if id < 0: return R.CAST[ - id - 1][0]
	return NAMES[id % NAMES.size()] + " " + ["А.", "Б.", "К.", "М.", "П.", "С."][id / NAMES.size()]

static func reply(p, parts, minute):
	if parts.size() != 5: return "Не удалось начать разговор"
	for j in range(1, 5):
		if not parts[j].is_valid_int() or parts[j].length() > 5: return "Не удалось начать разговор"
	var id = int(parts[1])
	var topic = int(parts[2])
	if id < - R.CAST.size() or id >= 168 or topic < 0 or topic >= QUESTIONS.size(): return "Нет собеседника"
	var pos = Vector2(int(parts[3]), int(parts[4])) / 4
	var here = Vector2(p.tx, p.tz) / 4 if p.has("tx") else preload("res://city.gd").PLACES.get(p.place, ["", Vector2.INF])[1]
	if here.distance_to(pos) > 3.5 or (p.place == "home" and p.room): return "Подойдите ближе"
	var dark = int(minute) % 1440 < 360 or int(minute) % 1440 >= 1320
	var n = abs(id) + int(minute / 1440)
	var k = str(id)
	var log = p.get("street_talk", {})
	var old = log.get(k, [])
	if old.is_empty() or minute - old[0] >= 15:
		p.social = mini(100, p.social + 6)
		log[k] = [minute, topic]
		p.street_talk = log
	if topic == 0: return NIGHT[n % NIGHT.size()] if dark else MOOD[n % MOOD.size()]
	if topic == 1:
		if id < 0: return "Сейчас мои планы такие • " + preload("res://city.gd").PLACES[R.status(p, - id - 1, minute)[0]][0]
		return "Домой, но сначала немного прогуляюсь." if dark else PLANS[n % PLANS.size()]
	if topic == 2: return R.REPLIES[ - id - 1] if id < 0 else HOBBIES[id % HOBBIES.size()]
	return TIPS[(n + 3) % TIPS.size()]

static func hit(g, pos):
	var best = INF
	var who = null
	var crowd = g.boulevard.crowd
	for j in range( - g.boulevard.walkers.size(), crowd.visible_positions.size()):
		if j < 0 and not g.boulevard.walkers[ - j - 1].visible: continue
		var point = g.boulevard.walkers[ - j - 1].position if j < 0 else crowd.visible_positions[j]
		if g.camera.is_position_behind(point): continue
		var feet = g.camera.unproject_position(point + Vector3.UP * 0.24)
		var head = g.camera.unproject_position(point + Vector3.UP * 1.79)
		var delta = pos.distance_to(Geometry2D.get_closest_point_to_segment(pos, feet, head))
		if delta > clampf(head.distance_to(feet) * 0.31, 12, 33): continue
		var score = delta + pos.distance_to((feet + head) * 0.5) * 0.2
		if score < best:
			best = score
			who = j if j < 0 else crowd.visible_ids[j]
	return who
