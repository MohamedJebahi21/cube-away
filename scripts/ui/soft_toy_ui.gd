extends RefCounted
## Shared Soft Toy theme setup and reusable raised-block controls.

const PALETTE := preload("res://ui/theme/palette.gd")
const FONT_PATH := "res://assets/fonts/Fredoka-Variable.ttf"
static var _theme_instance: Theme
static var _font_cache: Dictionary = {}


static func theme_for_tree() -> Theme:
	if _theme_instance != null:
		return _theme_instance
	var base_theme := load("res://ui/theme/exit_vector_theme.tres") as Theme
	_theme_instance = base_theme.duplicate(true) as Theme
	_define_variations()
	return _theme_instance


static func configure(control: Control) -> void:
	var shared_theme := theme_for_tree()
	control.theme = shared_theme
	var tree := control.get_tree()
	if tree != null and tree.root != null:
		tree.root.theme = shared_theme


static func font(weight: int = 500) -> Font:
	if _font_cache.has(weight):
		return _font_cache[weight] as Font
	var variation := FontVariation.new()
	variation.base_font = load(FONT_PATH) as Font
	var weight_axis := TextServerManager.get_primary_interface().name_to_tag("wght")
	variation.variation_opentype = {weight_axis: float(clampi(weight, 300, 700))}
	_font_cache[weight] = variation
	return variation


static func _define_variations() -> void:
	var variants := {
		"PrimaryButton": ["Button", PALETTE.CORAL, PALETTE.CORAL_EDGE, Color.WHITE, PALETTE.RADIUS_PILL, PALETTE.EDGE_BUTTON],
		"SecondaryButton": ["Button", PALETTE.SURFACE, PALETTE.BORDER, PALETTE.INK, PALETTE.RADIUS_PILL, PALETTE.EDGE_BUTTON],
		"ChipButton": ["Button", PALETTE.BUTTER, PALETTE.BUTTER_EDGE, PALETTE.INK, PALETTE.RADIUS_PILL, PALETTE.EDGE_CARD],
		"IconButton": ["Button", PALETTE.SURFACE, PALETTE.BORDER, PALETTE.INK, PALETTE.RADIUS_PILL, PALETTE.EDGE_BUTTON],
		"Tile": ["Button", PALETTE.SURFACE, PALETTE.BORDER, PALETTE.INK, PALETTE.RADIUS_MEDIUM, PALETTE.EDGE_CARD],
		"TileCurrent": ["Button", PALETTE.CORAL, PALETTE.CORAL_EDGE, Color.WHITE, PALETTE.RADIUS_MEDIUM, PALETTE.EDGE_CARD],
		"TileLocked": ["Button", PALETTE.SURFACE_SUNK, PALETTE.EDGE_SOFT, PALETTE.MUTED, PALETTE.RADIUS_MEDIUM, PALETTE.EDGE_CARD],
		"HudPill": ["Button", PALETTE.SURFACE, PALETTE.BORDER, PALETTE.INK, PALETTE.RADIUS_PILL, PALETTE.EDGE_CARD],
	}
	for type_name in variants:
		var spec: Array = variants[type_name]
		_theme_instance.set_type_variation(type_name, spec[0])
		_theme_instance.set_stylebox("normal", type_name, block_style(spec[1], spec[2], spec[4], spec[5]))
		_theme_instance.set_stylebox("hover", type_name, block_style(spec[1].lightened(0.04), spec[2], spec[4], spec[5]))
		_theme_instance.set_stylebox("pressed", type_name, block_style(spec[1].darkened(0.025), spec[2], spec[4], PALETTE.EDGE_PRESSED, 7))
		_theme_instance.set_stylebox("focus", type_name, focus_style(spec[1], spec[2], spec[4], spec[5]))
		_theme_instance.set_stylebox("disabled", type_name, block_style(PALETTE.SURFACE_SUNK, PALETTE.EDGE_SOFT, spec[4], spec[5]))
		_theme_instance.set_color("font_color", type_name, spec[3])
		_theme_instance.set_color("font_hover_color", type_name, spec[3])
		_theme_instance.set_color("font_pressed_color", type_name, spec[3])
		_theme_instance.set_color("font_disabled_color", type_name, PALETTE.MUTED)
		_theme_instance.set_font("font", type_name, font(700))
		_theme_instance.set_font_size("font_size", type_name, PALETTE.SIZE_BUTTON)
	_theme_instance.set_type_variation("Card", "PanelContainer")
	_theme_instance.set_stylebox("panel", "Card", card_style())
	_theme_instance.set_type_variation("TileCard", "PanelContainer")
	_theme_instance.set_stylebox("panel", "TileCard", card_style(PALETTE.SURFACE, PALETTE.BORDER, PALETTE.RADIUS_MEDIUM))
	_theme_instance.set_type_variation("HudCard", "PanelContainer")
	_theme_instance.set_stylebox("panel", "HudCard", card_style(PALETTE.SURFACE, PALETTE.BORDER, PALETTE.RADIUS_MEDIUM, false))
	_theme_instance.set_font("font", "Label", font(500))
	_theme_instance.set_font("font", "Button", font(600))
	_theme_instance.set_font_size("font_size", "Label", PALETTE.SIZE_BODY)
	_theme_instance.set_font_size("font_size", "Button", PALETTE.SIZE_BODY)
	_theme_instance.set_stylebox("normal", "ProgressBar", track_style())
	_theme_instance.set_stylebox("fill", "ProgressBar", track_style(PALETTE.MINT))


static func block_style(fill: Color, edge: Color, radius: int, depth: int, top_shift: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_width_bottom = depth
	style.border_color = edge
	style.expand_margin_bottom = depth
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 12 + top_shift
	style.content_margin_bottom = 12
	return style


static func focus_style(fill: Color, edge: Color, radius: int, depth: int) -> StyleBoxFlat:
	var style := block_style(fill, edge, radius, depth)
	style.set_border_width_all(3)
	style.border_width_bottom = depth
	style.border_color = PALETTE.INK
	return style


static func card_style(fill: Color = PALETTE.SURFACE, edge: Color = PALETTE.BORDER, radius: int = PALETTE.RADIUS_CARD, shadow: bool = true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_width_bottom = PALETTE.EDGE_CARD
	style.border_color = edge
	style.expand_margin_bottom = PALETTE.EDGE_CARD
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 22
	style.content_margin_bottom = 18
	if shadow:
		style.shadow_color = PALETTE.SHADOW
		style.shadow_size = 16
		style.shadow_offset = Vector2(0, 10)
	return style


static func track_style(fill: Color = PALETTE.SURFACE_SUNK) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(PALETTE.RADIUS_PILL)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	return style


static func panel(fill: Color = PALETTE.SURFACE, edge: Color = PALETTE.BORDER, radius: int = PALETTE.RADIUS_CARD, shadow: bool = true) -> PanelContainer:
	var result := PanelContainer.new()
	result.add_theme_stylebox_override("panel", card_style(fill, edge, radius, shadow))
	return result


static func button(text: String, variation: StringName, on_press: Callable = Callable(), target: Vector2 = Vector2.ZERO) -> Button:
	var result := Button.new()
	result.text = text
	result.theme_type_variation = variation
	result.custom_minimum_size = target if target != Vector2.ZERO else Vector2(PALETTE.TOUCH_TARGET, PALETTE.TOUCH_TARGET)
	result.focus_mode = Control.FOCUS_ALL
	result.accessibility_name = text
	result.add_theme_font_size_override("font_size", PALETTE.SIZE_BUTTON)
	result.set_meta("soft_toy_base_font_size", PALETTE.SIZE_BUTTON)
	if on_press.is_valid():
		result.pressed.connect(on_press)
	result.button_down.connect(_animate_down.bind(result))
	result.button_up.connect(_animate_up.bind(result))
	return result


static func heading(text: String, size: int = PALETTE.SIZE_H2, color: Color = PALETTE.INK) -> Label:
	var result := Label.new()
	result.text = text
	result.add_theme_font_override("font", font(700))
	result.add_theme_font_size_override("font_size", size)
	result.set_meta("soft_toy_base_font_size", size)
	result.add_theme_color_override("font_color", color)
	return result


static func meta(text: String) -> Label:
	var result := Label.new()
	result.text = text
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.add_theme_font_override("font", font(500))
	result.add_theme_font_size_override("font_size", PALETTE.SIZE_META)
	result.set_meta("soft_toy_base_font_size", PALETTE.SIZE_META)
	result.add_theme_color_override("font_color", PALETTE.MUTED)
	return result


static func pill(text: String, variation: StringName = &"HudPill") -> Button:
	var result := button(text, variation, Callable(), Vector2(PALETTE.TOUCH_TARGET * 1.5, PALETTE.TOUCH_TARGET))
	return result


static func _animate_down(button_control: Control) -> void:
	if button_control.is_inside_tree():
		button_control.create_tween().tween_property(button_control, "scale", Vector2(0.97, 0.96), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


static func _animate_up(button_control: Control) -> void:
	if button_control.is_inside_tree():
		var tween := button_control.create_tween()
		tween.tween_property(button_control, "scale", Vector2(1.015, 1.02), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(button_control, "scale", Vector2.ONE, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


static func apply_scale(node: Node, scale: float) -> void:
	if node is Control:
		var control := node as Control
		if control.has_meta("soft_toy_base_font_size"):
			var base_size := int(control.get_meta("soft_toy_base_font_size"))
			control.add_theme_font_size_override("font_size", maxi(14, roundi(float(base_size) * scale)))
	for child in node.get_children():
		apply_scale(child, scale)
