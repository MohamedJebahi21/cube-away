extends Control
## Lightweight in-engine boot splash with an automatic Home transition.

const UI := preload("res://scripts/ui/soft_toy_ui.gd")
const P := preload("res://ui/theme/palette.gd")

@export var preview_only := false


func _ready() -> void:
	UI.configure(self)
	_build()
	if preview_only:
		return
	modulate.a = 0.0
	var fade_in := create_tween()
	fade_in.tween_property(self, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await get_tree().create_timer(0.85).timeout
	var fade_out := create_tween()
	fade_out.tween_property(self, "modulate:a", 0.0, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fade_out.finished
	get_tree().change_scene_to_file("res://scenes/home_menu.tscn")


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = P.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 40)
	center.add_child(column)
	var logo := Control.new()
	logo.custom_minimum_size = Vector2(340, 340)
	column.add_child(logo)
	_add_block(logo, Vector2(8, 24), Vector2(66, 66), P.BUTTER, P.BUTTER_EDGE)
	_add_block(logo, Vector2(282, 40), Vector2(46, 46), P.MINT, P.MINT_EDGE)
	_add_block(logo, Vector2(272, 265), Vector2(62, 62), P.SKY, P.SKY_EDGE)
	var main := PanelContainer.new()
	main.position = Vector2(42, 44)
	main.size = Vector2(256, 256)
	main.add_theme_stylebox_override("panel", UI.card_style(P.CORAL, P.CORAL_EDGE, 60, true))
	logo.add_child(main)
	var arrow := UI.heading("➜", 116, Color.WHITE)
	arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	arrow.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	arrow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.add_child(arrow)
	var wordmark := UI.heading("EXIT VECTOR", P.SIZE_DISPLAY, P.INK)
	wordmark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(wordmark)
	var segments := HBoxContainer.new()
	segments.alignment = BoxContainer.ALIGNMENT_CENTER
	segments.add_theme_constant_override("separation", 14)
	for index in 6:
		var color := P.PALETTE[index] if index < P.PALETTE.size() else P.SURFACE_SUNK
		var edge := P.PALETTE_EDGES[index] if index < P.PALETTE_EDGES.size() else P.EDGE_SOFT
		var block := PanelContainer.new()
		block.custom_minimum_size = Vector2(52, 52)
		block.add_theme_stylebox_override("panel", UI.block_style(color, edge, P.RADIUS_MEDIUM, P.EDGE_CARD))
		segments.add_child(block)
	column.add_child(segments)


func _add_block(parent: Control, position: Vector2, size: Vector2, color: Color, edge: Color) -> void:
	var block := PanelContainer.new()
	block.position = position
	block.size = size
	block.add_theme_stylebox_override("panel", UI.block_style(color, edge, P.RADIUS_MEDIUM, P.EDGE_CARD))
	parent.add_child(block)
