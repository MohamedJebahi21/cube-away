extends CanvasLayer
## Shared Soft Toy colours and button/panel styles for the in-game HUD.
## Base of hud_level_select.gd, which is the base of hud.gd (class HUD).

const TOUCH_METRICS := preload("res://scripts/input/touch_metrics.gd")
const SOFT_TOY_UI := preload("res://scripts/ui/soft_toy_ui.gd")
const P := preload("res://ui/theme/palette.gd")
const PANEL_COLOR := P.SURFACE
const OVERLAY_PANEL_COLOR := P.SURFACE
const TEXT_COLOR := P.INK
const ACTION_BUTTON_FILL := P.SURFACE
const MUTED_TEXT := P.MUTED
const ACCENT := P.CORAL
const WARNING := P.CORAL_EDGE
const SOFT_BUTTON := P.SURFACE_SUNK


static func _difficulty_abbreviation(difficulty: String) -> String:
	match difficulty:
		"Very Easy": return "VE"
		"Easy": return "E"
		"Easy+": return "E+"
		"Medium": return "M"
		"Medium+": return "M+"
		"Hard": return "H"
		"Hard+": return "H+"
		"Very Hard": return "VH"
		"Expert": return "EX"
		_: return ""


static func _style_button(button: Button, fill: Color, text_color: Color) -> void:
	var edge := _edge_for(fill)
	var normal := SOFT_TOY_UI.block_style(fill, edge, P.RADIUS_PILL, P.EDGE_BUTTON)
	var hover := SOFT_TOY_UI.block_style(fill.lightened(0.035), edge, P.RADIUS_PILL, P.EDGE_BUTTON)
	var pressed := SOFT_TOY_UI.block_style(fill.darkened(0.035), edge, P.RADIUS_PILL, P.EDGE_PRESSED, 7)

	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	var focus := SOFT_TOY_UI.focus_style(fill, edge, P.RADIUS_PILL, P.EDGE_BUTTON)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", text_color)
	button.add_theme_color_override("font_hover_color", text_color)
	button.add_theme_color_override("font_pressed_color", text_color)
	button.add_theme_font_override("font", SOFT_TOY_UI.font(700))
	button.add_theme_font_size_override("font_size", P.SIZE_META - 4)
	button.accessibility_name = button.text


static func _panel_style(color: Color, radius: int) -> StyleBoxFlat:
	var style := SOFT_TOY_UI.card_style(color, _edge_for(color), maxi(radius, P.RADIUS_MEDIUM), true)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	return style


static func _edge_for(color: Color) -> Color:
	if color == P.CORAL:
		return P.CORAL_EDGE
	if color == P.MINT:
		return P.MINT_EDGE
	if color == P.BUTTER:
		return P.BUTTER_EDGE
	if color == P.SKY:
		return P.SKY_EDGE
	if color == P.SURFACE_SUNK:
		return P.EDGE_SOFT
	return P.BORDER


static func _bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(P.RADIUS_PILL)
	return style
