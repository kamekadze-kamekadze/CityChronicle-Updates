extends RefCounted
## The café catalog and its confirmation stay inside the Business phone app.
const Commercial = preload("res://commercial_0461.gd")
const Room = preload("res://commercial_room_0461.gd")
const Legacy = preload("res://business_045.gd")
const Coffee := Commercial.COFFEE

var mode := ""
var awaiting := false

func reset() -> void:
	mode = ""
	awaiting = false

func read_offer(app) -> Dictionary:
	return app.view().get("market", {})

func succeeded() -> void:
	reset()

func index(app, col, offer: Dictionary) -> void:
	if not mode.is_empty():
		catalog(app, col, offer)
		return
	var intro = app.card(col)
	app.label(intro, "У вас пока нет бизнеса", 18, app.Mint)
	app.label(intro, "Откройте кофейную точку и управляйте её счётом, запасами и сотрудниками.", 13)
	app.button(intro, "Купить бизнес", choose.bind(app, "buy"), true)
	app.button(intro, "Арендовать бизнес", choose.bind(app, "rent"))
	app.label(intro, str(offer.get("status", "")), 13, app.Warm)

func choose(app, choice: String) -> void:
	mode = choice
	app.show()

func leave(app) -> void:
	reset()
	app.show()

func catalog(app, col, offer: Dictionary) -> void:
	app.phone.back_to(leave.bind(app))
	app.button(col, "← Назад", leave.bind(app))
	var rent := mode == "rent"
	app.label(col, "Каталог • %s" % ("Аренда" if rent else "Покупка"), 17, app.Mint)
	var card = app.card(col)
	var unit: Array = Commercial.UNITS[Coffee]
	app.label(card, str(unit[0]), 18, app.Mint)
	app.label(card, "%s • %s • %d м²" % [unit[2], unit[1], unit[4]], 13)
	var preview := Room.new()
	preview.name = "CafeMarketRoomPreview"
	card.add_child(preview)
	preview.render_room(Coffee, int(offer.get("finish", 0)))
	app.label(card, "3D-вид помещения • стойка, кофемашина и столики входят в оснащение", 12)
	app.label(card, "1 рабочее место • бариста", 13)
	app.label(card, str(offer.get("status", "")), 13, app.Warm)
	app.label(card, "Покупка: %d ₽ за помещение и %d ₽ за лицензию" % [int(offer.get("buy_premises", 0)), int(offer.get("buy_license", 0))])
	app.label(card, "Аренда: %d ₽ / %d игровых дней • временное право работы включено" % [int(offer.get("rent_price", 0)), Commercial.TERM])
	var quote := breakdown(offer, mode)
	var startup := int(offer.get("first_stock", Legacy.STOCK_COST))
	app.label(card, "Начальные вложения: %d ₽%s" % [int(quote.total) + startup, (" (в том числе %d ₽ на ингредиенты, оплачиваются отдельно)" % startup) if startup > 0 else " (первая партия уже в запасе)"])
	app.label(card, "За обслуженную партию: %d–%d ₽ самостоятельно или %d–%d ₽ с сотрудником. Прогноз, не гарантированный доход." % [
		Legacy.price(false, -10), Legacy.price(false, 10), Legacy.price(true, -10), Legacy.price(true, 10)], 12)
	app.label(card, "Ингредиенты: %d ₽ за партию. Зарплата зависит от договора; при аренде учитывается стоимость продления." % Legacy.STOCK_COST, 12)
	var buy = app.button(card, "Выбрать помещение · Центральная, 5", quote_for.bind(app, mode), true)
	buy.disabled = not offer.get(mode, false) or awaiting
	if not offer.get(mode, false):
		app.label(card, "Сейчас нельзя оформить на этих условиях.", 13, app.Warm)

static func breakdown(offer: Dictionary, op: String) -> Dictionary:
	var rent := op == "rent"
	return {
		"premises": 0 if rent else int(offer.get("buy_premises", 0)),
		"license": 0 if rent else int(offer.get("buy_license", 0)),
		"rent": int(offer.get("rent_price", 0)) if rent else 0,
		"total": int(offer.get("rent_price" if rent else "buy_price", 0)),
	}

func quote_for(app, choice: String) -> void:
	var offer := read_offer(app)
	if awaiting or not offer.get(choice, false):
		app.show()
		return
	var quote := breakdown(offer, choice)
	var revision := int(offer.get("revision", 0))
	var renting := choice == "rent"
	var col = app.dialog_column("Аренда предприятия" if renting else "Покупка предприятия")
	app.phone.back_to(app.show)
	var card = app.card(col)
	app.label(card, "Кофейная точка «Липа» • Центральная, 5", 17, app.Mint)
	app.label(card, "Отдельная цена предприятия: 0 ₽")
	app.label(card, "Покупка помещения: %d ₽" % quote.premises)
	app.label(card, "Лицензия: %d ₽" % quote.license)
	app.label(card, "Аренда на %d игровых дней: %d ₽" % [Commercial.TERM, quote.rent])
	if offer.get("premises", false): app.label(card, "Право на помещение уже есть, повторное списание не требуется.", 12)
	if renting: app.label(card, "После окончания аренды работа остановится, пока не восстановлено право на помещение.", 12)
	app.label(card, "Итого из личных наличных: %d ₽" % quote.total, 17, app.Mint)
	var confirm = app.button(col, "Подтвердить", send.bind(app, choice, revision, int(quote.total)), true)
	if float(app.phone.game.me.get("cash", 0.0)) < int(quote.total):
		confirm.disabled = true
		app.label(col, "Недостаточно личных наличных.", 13, app.Warm)
	app.button(col, "Отмена", app.show)

func send(app, choice: String, revision: int, total: int) -> void:
	var phone = app.phone
	if awaiting or phone.social_seq >= 0:
		return
	# Keep the standard phone command, versioned terms, and host rollback.
	awaiting = not phone.game.moving() and phone.game.queue.is_empty()
	phone.company_send("%s:%d:%d" % [choice, revision, total])
