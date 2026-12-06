extends Control
## Internal reference scene for checking Soft Toy components. Not linked in game navigation.

const UI := preload("res://scripts/ui/soft_toy_ui.gd")
const P := preload("res://ui/theme/palette.gd")


func _ready() -> void:
	UI.configure(self)
	var background := ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.color = P.BG
	add_child(background)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 24)
	scroll.add_child(column)
	column.add_child(UI.heading("Soft Toy UI Gallery", P.SIZE_H1, P.CORAL))
	var buttons := HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 16)
	buttons.add_theme_constant_override("v_separation", 18)
	column.add_child(buttons)
	for label in ["PrimaryButton", "SecondaryButton", "ChipButton", "IconButton", "Tile", "TileCurrent", "TileLocked", "HudPill"]:
		var button := UI.button(label, StringName(label))
		button.custom_minimum_size = Vector2(190, P.TOUCH_TARGET)
		buttons.add_child(button)
	var cards := HFlowContainer.new()
	column.add_child(cards)
	for title in ["Card", "TileCard", "HudCard"]:
		var card := PanelContainer.new()
		card.theme_type_variation = StringName(title)
		card.custom_minimum_size = Vector2(240, 132)
		var label := UI.heading(title, P.SIZE_H2)
		card.add_child(label)
		cards.add_child(card)
	var sample := UI.panel(P.SURFACE_SUNK, P.EDGE_SOFT, P.RADIUS_CARD, false)
	sample.custom_minimum_size = Vector2(0, 116)
	sample.add_child(UI.meta("Disabled, hover, focus, selected, locked and pressed states are represented above."))
	column.add_child(sample)
