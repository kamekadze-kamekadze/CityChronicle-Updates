extends AcceptDialog
## No command, host, account, or save access: this window only shows an in-game estimate.
const Calc = preload("res://mortgage_046.gd")
var price: int
var cash: int
var down: SpinBox
var term: SpinBox
var notice: Label
var summary: Label
var chart: DebtChart
var rows: Label

class DebtChart extends Control:
	var points: Array = []
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("142a35"))
		if points.size() < 2 or points[0] <= 0: return
		var path := PackedVector2Array()
		for i in range(points.size()):
			path.append(Vector2(8.0 + float(i) * (size.x - 16.0) / (points.size() - 1), 8.0 + (1.0 - float(points[i]) / points[0]) * (size.y - 16.0)))
		draw_polyline(path, Color("76d9c2"), 2.5, true)

func show_estimate(listing: String, property_cost: int, balance: int) -> void:
	price = property_cost
	cash = maxi(balance, 0)
	title = "Ипотечный калькулятор • только расчёт"
	ok_button_text = "Закрыть"
	var vertical := VBoxContainer.new()
	add_child(vertical)
	notice = Label.new()
	var rate_text := String.num(Calc.PREVIEW_MONTHLY_RATE_BPS / 100.0, 2).replace(".", ",")
	notice.text = "%s\nСтавка: %s%% за игровой месяц. Это расчёт, ипотека не выдаётся." % [listing, rate_text]
	notice.custom_minimum_size.x = 290
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vertical.add_child(notice)
	var inputs := GridContainer.new()
	inputs.columns = 2
	vertical.add_child(inputs)
	down = input(inputs, "Первоначальный взнос", 0, price, int(Calc.example(price, cash).get("down_payment", 0)))
	term = input(inputs, "Срок, игровых месяцев", 1, Calc.MAX_MONTHS, Calc.PREVIEW_MONTHS)
	summary = Label.new()
	summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vertical.add_child(summary)
	chart = DebtChart.new()
	chart.custom_minimum_size.y = 70
	vertical.add_child(chart)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 88
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vertical.add_child(scroll)
	rows = Label.new()
	scroll.add_child(rows)
	down.value_changed.connect(recalculate)
	term.value_changed.connect(recalculate)
	confirmed.connect(queue_free)
	close_requested.connect(queue_free)
	canceled.connect(queue_free)
	recalculate()
	popup_centered(Vector2i(440, 405))

func input(parent: Control, label_text: String, minimum: int, maximum: int, initial: int) -> SpinBox:
	var caption := Label.new()
	caption.text = label_text
	parent.add_child(caption)
	var field := SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.value = initial
	field.step = 1
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(field)
	return field

func recalculate(_value := 0.0) -> void:
	var quote := Calc.quote(price, int(down.value), int(term.value), Calc.PREVIEW_MONTHLY_RATE_BPS, cash)
	if not quote.ok: return
	summary.text = "Цена: %d ₽  •  Сумма кредита: %d ₽\nПервый / последний платёж: %d / %d ₽\nПлатежей: %d  •  Переплата: %d ₽\nПосле взноса: %d ₽%s" % [price, quote.principal, quote.first_payment, quote.last_payment, quote.term, quote.total_interest, quote.cash_after_down, "" if quote.affordable else " (недостаточно средств)"]
	var lines := PackedStringArray(["Месяц  •  Платёж  •  Остаток долга"])
	chart.points = [quote.principal]
	for payment in quote.schedule:
		lines.append("%d  •  %d ₽  •  %d ₽" % [payment.month, payment.payment, payment.remaining])
		chart.points.append(payment.remaining)
	rows.text = "\n".join(lines)
	chart.queue_redraw()
