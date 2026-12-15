extends RefCounted

static func ask(parent, game, title, cost, command):
	if game.me.is_empty() or game.moving() or not game.queue.is_empty(): return
	if parent.has_node("Purchase"): return
	var box = ConfirmationDialog.new()
	box.name = "Purchase"
	parent.add_child(box)
	box.title = "Подтверждение покупки"
	box.dialog_text = "%s\nСтоимость   %d ₽\nНаличные   %d ₽\nОстанется   %d ₽" % [title, cost, game.me.cash, game.me.cash - cost]
	box.ok_button_text = "Купить за %d ₽" % cost
	box.cancel_button_text = "Отмена"
	for b in [box.get_ok_button(), box.get_cancel_button()]: b.custom_minimum_size = Vector2(175, 51)
	if game.me.cash < cost:
		box.dialog_text = "%s\nСтоимость   %d ₽\nНе хватает   %d ₽" % [title, cost, cost - game.me.cash]
		box.get_ok_button().disabled = true
	box.confirmed.connect( func():
		if not game.me.is_empty() and game.me.cash >= cost and not game.moving() and game.queue.is_empty():
			command.call()
		box.queue_free(), CONNECT_ONE_SHOT)
	box.canceled.connect(box.queue_free)
	box.popup_centered(Vector2i(510, 245))
