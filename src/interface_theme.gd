extends RefCounted
const INK := Color("#101D26")
const PANEL := Color("#192C38")
const MINT := Color("#8FE0CA")
const GOLD := Color("#FFD69C")
const LIGHT := Color("#F2FBF8")
const DIM := Color("#B5D1CF")

static func card(color: Color, radius := 15, padding := 12) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = color
	skin.set_corner_radius_all(radius)
	skin.set_content_margin_all(padding)
	return skin

static func build() -> Theme:
	var theme := Theme.new()
	theme.default_font_size = 17
	var surface := card(PANEL)
	var hover := card(Color("#274753"))
	var down := card(Color("#2C5659"))
	var disabled := card(Color("#172832"))
	var focus := card(Color.TRANSPARENT)
	focus.border_color = MINT
	focus.set_border_width_all(2)
	var input := card(INK)
	for kind in ["Button", "OptionButton", "CheckButton"]:
		theme.set_stylebox("normal", kind, surface)
		theme.set_stylebox("hover", kind, hover)
		theme.set_stylebox("pressed", kind, down)
		theme.set_stylebox("disabled", kind, disabled)
		theme.set_stylebox("focus", kind, focus)
		theme.set_color("font_color", kind, LIGHT)
		theme.set_color("font_hover_color", kind, LIGHT)
		theme.set_color("font_pressed_color", kind, LIGHT)
		theme.set_color("font_disabled_color", kind, DIM.darkened(0.22))
	theme.set_stylebox("normal", "LineEdit", input)
	theme.set_stylebox("focus", "LineEdit", focus)
	theme.set_color("font_color", "LineEdit", LIGHT)
	theme.set_color("font_placeholder_color", "LineEdit", DIM)
	theme.set_color("font_color", "Label", LIGHT)
	var badge := card(Color("#152832E8"), 12)
	badge.content_margin_top = 5
	badge.content_margin_bottom = 5
	theme.set_stylebox("normal", "Label", badge)
	theme.set_stylebox("panel", "PanelContainer", card(Color("#101D26F5"), 22, 14))
	return theme

static func safe_region(viewport: Viewport) -> Rect2:
	var content := viewport.get_visible_rect()
	if not OS.has_feature("android"):
		return content
	var bounds := DisplayServer.get_display_safe_area()
	var win_size := DisplayServer.window_get_size()
	if bounds.size.x <= 0 or bounds.size.y <= 0 or win_size.x <= 0 or win_size.y <= 0:
		return content
	var window := Rect2(DisplayServer.window_get_position(), win_size)
	var safe := Rect2(bounds).intersection(window)
	if not safe.has_area():
		return content
	var ratio := content.size / window.size
	return Rect2(content.position + (safe.position - window.position) * ratio, safe.size * ratio)
