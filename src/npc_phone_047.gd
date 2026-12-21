extends RefCounted
## Presentation only. Actions go through the host. Never show NPC wallets/traits
## or positions of private contacts beyond the player's observable snapshot.
const R = preload("res://residents.gd")
const Portrait = preload("res://portrait.gd")
const PAGE_SIZE := 12
const INK := Color("a0ecd6")

var phone
var search := ""
var filter := 0
var offset := 0

func enabled() -> bool:
	return phone.game.latest.has("npc_047") or phone.game.latest.has("npc_contacts_047")

func relation(row: Dictionary) -> String:
	return str(row.get("relationship", "Знакомый"))

func contact_rows() -> Array:
	var me: Dictionary = phone.game.me
	var latest: Dictionary = phone.game.latest
	var directory := {}
	var updates = latest.get("npc_contacts_047", {})
	var received = updates.get("contacts", []) if updates is Dictionary else updates
	if received is Array:
		for entry in received:
			if not entry is Dictionary: continue
			var id := int(entry.get("id",-1))
			if id >= 0 and id < R.COUNT: directory[id] = entry
	for key in me.get("friends", {}):
		var id := int(key)
		if id < 0 or id >= R.COUNT or str(id) != key: continue
		if directory.has(id): continue
		var old: Dictionary = me.friends[key]
		var history: Array = old.get("memory", [])
		var last := int(history[-1][0]) if not history.is_empty() else -1
		directory[id] = {"id":id,"familiarity":int(old.get("bond",0)), "last":last,
			"relationship":"Неприятель" if old.get("offended",false) else ("Друг" if old.get("bond",0) >= 35 else "Знакомый")}
	var rows := directory.values()
	rows.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		var am := int(a.get("last",-1))
		var bm := int(b.get("last",-1))
		return am > bm if am != bm else int(a.id) < int(b.id))
	return rows

func contact(id: int) -> Dictionary:
	for row in contact_rows():
		if int(row.id) == id: return row
	return {}

func identity(id: int, known: Dictionary) -> Dictionary:
	var public: Dictionary = phone.game.latest.get("npc_profiles_047",{}).get(str(id), {})
	var legacy: Array = R.citizen(id)
	return {"name":str(public.get("name",known.get("name",legacy[0]))),
		"job":str(public.get("job",known.get("job",legacy[5]))),
		"age":int(public.get("age",known.get("age",R.age(id)))),
		"style":public.get("style",known.get("style",phone.game.citizen_style(id))),
		"look":int(public.get("look",known.get("look",R.look(id)))),
		"hireable":bool(public.get("hireable",false))}

func open_contacts() -> void:
	phone.screen("Контакты")
	phone.back_to(phone.home)
	var tools := HBoxContainer.new()
	phone.body.add_child(tools)
	phone.key(tools,"Справочник",phone.contact_dialer)
	var filters := OptionButton.new()
	filters.add_item("Все")
	filters.add_item("Друзья")
	filters.add_item("Недавние")
	filters.add_item("По профессии")
	filters.select(filter)
	filters.custom_minimum_size.y = 43
	tools.add_child(filters)
	var query := LineEdit.new()
	query.placeholder_text = "Имя или профессия"
	query.text = search
	query.max_length = 64
	phone.body.add_child(query)
	var list: VBoxContainer = phone.mail_scroll()
	query.text_changed.connect(func(value: String):
		search = value.strip_edges()
		offset = 0
		fill_contacts(list))
	filters.item_selected.connect(func(i: int):
		filter = i
		offset = 0
		fill_contacts(list))
	fill_contacts(list)

func filtered() -> Array:
	var result := []
	var query := search.to_lower()
	var minute := int(phone.game.latest.get("minutes",0))
	for row in contact_rows():
		var person := identity(int(row.id),row)
		if not query.is_empty() and query not in (person.job if filter == 3 else person.name + " " + person.job).to_lower(): continue
		if filter == 1 and int(row.get("familiarity",0)) < 35 and relation(row) not in ["Друг","Близкий друг"]: continue
		if filter == 2 and int(row.get("last",-1)) < maxi(0,minute-1440): continue
		result.append(row)
	return result

func fill_contacts(list: VBoxContainer) -> void:
	for node in list.get_children():
		list.remove_child(node)
		node.queue_free()
	var rows := filtered()
	if rows.is_empty():
		phone.line("Здесь будут люди, с которыми вы познакомились." if search.is_empty() and filter == 0 else "Нет контактов по этому фильтру.",14,list)
		return
	offset = clampi(offset,0,(rows.size()-1)/PAGE_SIZE)
	for row in rows.slice(offset*PAGE_SIZE,(offset+1)*PAGE_SIZE):
		var person := identity(int(row.id),row)
		var panel := HBoxContainer.new()
		list.add_child(panel)
		face(panel,person)
		var text := VBoxContainer.new()
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_child(text)
		phone.key(text,person.name,phone.profile.bind(int(row.id)), "244c60").custom_minimum_size.y = 42
		var summary: Label = phone.line("%s • %s\n%s" % [person.job,relation(row),last_seen(int(row.get("last",-1)))],12,text)
		summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var page := HBoxContainer.new()
	list.add_child(page)
	if offset > 0: phone.key(page,"←",func(): offset -= 1; fill_contacts(list))
	phone.line("%d / %d" % [offset+1,ceili(float(rows.size())/PAGE_SIZE)],14,page)
	if (offset+1)*PAGE_SIZE < rows.size(): phone.key(page,"→", list_next.bind(list))

func list_next(list: VBoxContainer) -> void:
	offset += 1
	fill_contacts(list)

func face(parent: Control, person: Dictionary) -> void:
	var portrait := Portrait.new()
	portrait.custom_minimum_size = Vector2(60,58)
	parent.add_child(portrait)
	portrait.configure(person,phone.game.palette,int(phone.game.latest.get("minutes",0)))

static func last_seen(minute: int) -> String:
	return "Нет истории" if minute < 0 else "День %d, %02d:%02d" % [minute/1440+1,(minute/60)%24,minute%60]

func observed(id: int) -> Array:
	var row = phone.game.latest.get("npc_047",{}).get(str(id),[])
	if not row is Array or row.size() < 7 or row[6] or not row[4] is Array or row[4].size() != 2: return []
	return row

func card(id: int) -> void:
	var known := contact(id)
	var person := identity(id,known)
	var state := observed(id)
	phone.screen(person.name)
	phone.back_to(open_contacts)
	var list: VBoxContainer = phone.mail_scroll()
	var row := HBoxContainer.new()
	list.add_child(row)
	face(row,person)
	var detail: Label = phone.line("%s • %d г." % [person.job,person.age],15,row)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	detail.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	detail.add_theme_color_override("font_color", INK)
	if phone.social_result != "":
		phone.line(phone.social_result,14,list)
		phone.social_result = ""
	if not known.is_empty():
		phone.line("%s • Знакомство %d/100" % [relation(known),int(known.get("familiarity",0))],15,list)
		phone.line("Последняя встреча: " + last_seen(int(known.get("last",-1))),13,list)
	else: phone.line("Вы пока не знакомы",14,list)
	var near := false
	if not state.is_empty():
		phone.line(str(state[1]),15,list)
		var pos := Vector2(float(state[4][0]),float(state[4][1]))
		near = R.close_by(phone.game.me,[state[0],state[1],state[2],state[3],pos])
	else: phone.line("Сейчас не в поле зрения",14,list)
	if near:
		if known.is_empty():
			phone.key(list,"Познакомиться",phone.npc_social.bind(id,"meet"),"127563")
		else:
			phone.key(list,"Поздороваться",phone.npc_social.bind(id,"hello"),"127563")
			phone.key(list,"Поговорить",phone.npc_social.bind(id,"talk"),"127563")
		phone.key(list,"Узнать о жителе",phone.npc_social.bind(id,"info"))
		if person.hireable:
			phone.key(list,"Предложить работу",phone.npc_hiring)
	elif not state.is_empty(): phone.line("Подойдите ближе для разговора.",13,list)
	if phone.game.me.get("friends",{}).has(str(id)) or id < 8:
		phone.key(list,"Прежние знакомства и встречи",phone.legacy_profile.bind(id))
