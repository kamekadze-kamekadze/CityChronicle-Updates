extends RefCounted
## Career records are optional, private player fields. Host owns time and commits all changes.
const JOBS = {
	"barista": {"name":"Бариста", "employer":"Кафе «Липа»", "skill":"Кулинария", "base":1200,
		"steps":[["cafe","Приготовить кофе"],["cafe","Подать заказ за третий столик"]],
		"ranks":["Стажёр","Бариста","Старший бариста","Администратор","Управляющий"]},
	"courier": {"name":"Курьер", "employer":"Пекарня", "skill":"Логистика", "base":1500,
		"steps":[["bakery","Забрать коробку с выпечкой"],["cafe","Передать коробку получателю"]],
		"ranks":["Новичок","Курьер","Опытный курьер","Старший курьер","Диспетчер"]},
	"clerk": {"name":"Продавец", "employer":"Маркет", "skill":"Продажи", "base":1250,
		"steps":[["market","Принять товар"],["atelier","Проверить витрину"],["atelier","Обслужить покупателя"]],
		"ranks":["Стажёр","Продавец","Консультант","Старший смены","Администратор"]},
	"office": {"name":"Офисный сотрудник", "employer":"Отдел учёта банка", "skill":"Учёт", "base":1400,
		"steps":[["bank","Принять документы у стойки"],["bank","Сверить реестр выплат"],["bank","Сдать отчёт"]],
		"ranks":["Стажёр","Делопроизводитель","Специалист","Старший специалист","Руководитель"]},
	"cleaner": {"name":"Уборщик", "employer":"Служба квартала", "skill":"Обслуживание", "base":1150,
		"steps":[["square","Собрать инвентарь"],["park","Убрать площадку у пруда"],["court","Убрать садовый двор"]],
		"ranks":["Стажёр","Уборщик","Мастер участка","Бригадир","Начальник участка"]},
}
const HISTORY_MAX = 30
const COURSE_COST = 300
const COURSE_TIME = 180
const SHIFT_MINUTES = 15
const ENERGY_COST = 20

static func profile(p: Dictionary) -> Dictionary:
	var item = p.get("career_045", {})
	if not item is Dictionary: item = {}
	var job := str(item.get("job", ""))
	if not JOBS.has(job): job = ""
	var active = item.get("active", {})
	if not active is Dictionary or job.is_empty() or not whole(active.get("step"), 0, JOBS[job].steps.size() - 1) or not whole(active.get("day")) or not whole(active.get("started")) or not whole(active.get("last"), -1):
		active = {}
	else:
		active = active.duplicate()
		active.late = active.get("late", false) == true
		active.break_used = active.get("break_used", false) == true
	var study = item.get("study", {})
	if not study is Dictionary or not JOBS.has(study.get("job")) or not whole(study.get("due")): study = {}
	var xp: Dictionary = {}
	var certificates: Dictionary = {}
	var old_xp = item.get("xp", {})
	var old_certs = item.get("certificates", {})
	for id in JOBS:
		if old_xp is Dictionary and whole(old_xp.get(id), 0, 100): xp[id] = int(old_xp[id])
		if old_certs is Dictionary and old_certs.get(id) == true: certificates[id] = true
	var old_history = item.get("history", [])
	var history: Array = []
	if old_history is Array:
		for row in old_history.slice(0, HISTORY_MAX):
			if row is Dictionary and whole(row.get("minute")) and JOBS.has(row.get("job")) and row.get("event") is String and whole(row.get("amount"), -10000000, 10000000): history.append(row)
	var stamp = item.get("paid_day", -1)
	return {"job":job, "active":active, "xp":xp, "certificates":certificates, "study":study, "history":history, "paid_day":int(stamp) if whole(stamp, -1) else -1}

static func whole(value, minimum: int = 0, maximum: int = 10000000000) -> bool:
	return (value is int or value is float) and value >= minimum and value <= maximum and value == int(value)

static func level(p: Dictionary, id: String) -> int:
	var c := profile(p)
	var xp := clampi(int(c.xp.get(id, 0)), 0, 100)
	if not c.certificates.get(id, false): return mini(1, xp / 20)
	return mini(4, xp / 20)

static func pay(p: Dictionary, id: String, config: Dictionary = {}) -> int:
	var base := int(JOBS.get(id, {}).get("base", 0))
	if id == "barista": base = int(config.get("pay", base))
	return base + 75 * level(p, id)

static func work_uniform(p: Dictionary, m: int) -> String:
	var offer = p.get("career_045", {})
	if not offer is Dictionary or not JOBS.has(offer.get("job")): return ""
	var shift = offer.get("active")
	if not shift is Dictionary or shift.get("day") != int(m / 1440) or not scheduled(m): return ""
	return offer.job

static func scheduled(m: int) -> bool:
	return (m / 1440) % 7 < 5 and m % 1440 >= 480 and m % 1440 < 1080

static func entry(c: Dictionary, m: int, job: String, event: String, amount: int = 0):
	c.history.push_front({"minute":m, "job":job, "event":event, "amount":amount})
	if c.history.size() > HISTORY_MAX: c.history.resize(HISTORY_MAX)

static func apply(p: Dictionary, action: String, m: int, config: Dictionary = {}) -> String:
	var parts := action.split(":")
	if parts.size() < 2: return "Действие не найдено"
	var op := parts[1]
	if parts.size() != (3 if op in ["hire","task","study"] else 2): return "Некорректное действие"
	if op not in ["hire","quit","start","task","break","study","graduate","cancel"]: return "Действие не найдено"
	var arg := parts[2] if parts.size() == 3 else ""
	var c := profile(p)
	var id := str(c.job)
	var day := m / 1440
	if not c.active.is_empty() and (int(c.active.day) != day or not scheduled(m)):
		entry(c, m, id, "Смена пропущена")
		c.active = {}
		p.career_045 = c
	match op:
		"hire":
			if not JOBS.has(arg): return "Вакансия не найдена"
			if id != "": return "Сначала завершите прежнюю работу"
			c.job = arg
			entry(c, m, arg, "Трудоустройство")
		"quit":
			if id == "" or not c.active.is_empty(): return "Дождитесь окончания смены"
			c.job = ""
			entry(c, m, id, "Увольнение")
		"start":
			if not JOBS.has(id): return "Сначала выберите профессию"
			if not scheduled(m): return "Смены: будни, 08:00–18:00"
			if m % 1440 > 1080 - SHIFT_MINUTES: return "До конца рабочего дня слишком мало времени"
			if day == int(c.paid_day) or not c.active.is_empty(): return "Смена уже начата или оплачена"
			if p.get("shift", false) or p.has("contract"): return "Сначала закончите прежнее задание"
			if p.get("energy", 0) < ENERGY_COST: return "Сначала отдохните"
			if p.place != JOBS[id].steps[0][0]: return "Подойдите к месту работы"
			c.active = {"step":0,"day":day,"started":m,"last":m - 1,"late":m % 1440 >= 600,"break_used":false}
		"cancel":
			if c.active.is_empty(): return "Нет активной смены"
			c.active = {}
			entry(c, m, id, "Смена отменена без оплаты")
		"break":
			if c.active.is_empty() or bool(c.active.break_used): return "Перерыв сейчас недоступен"
			c.active.break_used = true
			c.active.last = m + 4
		"task":
			if not JOBS.has(id) or c.active.is_empty(): return "Сначала начните смену"
			if not scheduled(m):
				c.active = {}
				p.career_045 = c
				return "Рабочий день окончен"
			var step := int(c.active.step)
			var steps: Array = JOBS[id].steps
			if arg != str(step) or step < 0 or step >= steps.size(): return "Этап уже пройден или ещё недоступен"
			if p.place != steps[step][0]: return "Подойдите к месту задания"
			if m <= int(c.active.last): return "Подождите игровую минуту"
			if step == steps.size() - 1:
				if m - int(c.active.started) < SHIFT_MINUTES: return "Смена длится минимум 15 игровых минут"
				if p.get("energy", 0) < ENERGY_COST: return "Недостаточно сил, чтобы закончить смену"
				var reward := pay(p, id, config)
				var old_level := level(p, id)
				p.cash += reward
				p.energy -= ENERGY_COST
				c.xp[id] = mini(100, int(c.xp.get(id, 0)) + (5 if c.active.late else 8))
				c.paid_day = day
				c.active = {}
				entry(c, m, id, "Зарплата", reward)
				p.career_045 = c
				var new_level := level(p, id)
				if new_level > old_level:
					entry(c, m, id, "Повышение: " + JOBS[id].ranks[new_level])
					return "Смена завершена • +%d ₽ · повышение: %s" % [reward, JOBS[id].ranks[new_level]]
				return "Смена завершена • +%d ₽" % reward
			c.active.step = step + 1
			c.active.last = m
		"study":
			if not JOBS.has(arg): return "Курс не найден"
			if not c.study.is_empty() or c.certificates.get(arg, false): return "Обучение уже начато или завершено"
			if int(c.xp.get(arg, 0)) < 8: return "Нужен опыт одной полной смены"
			if p.cash < COURSE_COST: return "Недостаточно денег"
			p.cash -= COURSE_COST
			c.study = {"job":arg, "due":m + COURSE_TIME}
			entry(c, m, arg, "Оплата курса", -COURSE_COST)
		"graduate":
			if c.study.is_empty() or m < int(c.study.due): return "Курс ещё не закончен"
			var course := str(c.study.job)
			c.certificates[course] = true
			c.study = {}
			entry(c, m, course, "Сертификат")
	p.career_045 = c
	match op:
		"hire": return "Вы приняты на работу • форма доступна на смене"
		"start": return "Смена началась • надета рабочая форма"
		"cancel": return "Смена отменена • обычная одежда возвращена"
		"task": return "Этап завершён • следуйте новой цели"
		"break": return "Перерыв • 5 игровых минут"
		"study": return "Курс начат"
		"graduate": return "Сертификат получен"
	return "Вы уволились"
