class_name StoreMenu
extends Control
## The Store, opened from the main menu: a storefront (striped awning, "Store" sign) with a
## two-row grid of item cards (picture, name, price) that scrolls sideways, with arrows and a
## scroll bar. Clicking a card you can afford buys the item; what you buy is worn from the
## Locker on the Character screen (see CharacterMenu), not here. Coins count once each, the
## first time they're collected (see Settings).

signal closed

const CARD_SIZE: Vector2 = Vector2(170, 196)
const COLUMNS_SHOWN: int = 3
const GAP: int = 12
const AWNING_RED := Color(0.82, 0.16, 0.18)

var _balance: Label
var _scroll: ScrollContainer
var _cards: Dictionary = {}  # Item id -> Button.


func _ready() -> void:
	theme = UiStyle.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.03, 0.04, 0.08, 0.72)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var front := VBoxContainer.new()
	front.add_theme_constant_override("separation", 0)
	center.add_child(front)
	var awning := Awning.new()
	awning.custom_minimum_size = Vector2(COLUMNS_SHOWN * (CARD_SIZE.x + GAP) + 170, 70)
	front.add_child(awning)

	var shop := PanelContainer.new()
	shop.add_theme_stylebox_override("panel", UiStyle.card_box(Color(0.09, 0.1, 0.15)))
	front.add_child(shop)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	shop.add_child(column)

	var header := HBoxContainer.new()
	column.add_child(header)
	_balance = Label.new()
	_balance.add_theme_font_size_override("font_size", 22)
	_balance.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_balance.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_balance.size_flags_stretch_ratio = 1.0
	header.add_child(_balance)
	var sign_label := Label.new()
	sign_label.text = "Store"
	sign_label.add_theme_font_size_override("font_size", 38)
	sign_label.add_theme_color_override("font_color", Color(0.45, 0.7, 1.0))
	sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sign_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(sign_label)
	var back_box := HBoxContainer.new()
	back_box.alignment = BoxContainer.ALIGNMENT_END
	back_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(back_box)
	var back := UiStyle.accent(Button.new())
	back.text = "Back"
	back.custom_minimum_size = Vector2(110, 0)
	back.pressed.connect(close)
	back_box.add_child(back)

	var note := Label.new()
	note.text = "Buy things here, then wear them from the Locker: Character ▸ hanger button."
	note.add_theme_color_override("font_color", UiStyle.TEXT_DIM)
	note.add_theme_font_size_override("font_size", 15)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(note)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	row.add_child(_arrow("◀", -1))
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(COLUMNS_SHOWN * (CARD_SIZE.x + GAP) - GAP, 2 * (CARD_SIZE.y + GAP) + 14)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	row.add_child(_scroll)
	row.add_child(_arrow("▶", 1))
	var grid := GridContainer.new()
	grid.columns = ceili(Outfits.ITEMS.size() / 2.0)
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	_scroll.add_child(grid)
	# Two rows filled column by column, so the items read in order as you scroll.
	var ids: Array = Outfits.ITEMS.keys()
	for r in 2:
		for c in grid.columns:
			var i: int = c * 2 + r
			if i < ids.size():
				grid.add_child(_card(ids[i]))
			else:
				var empty := Control.new()
				empty.custom_minimum_size = CARD_SIZE
				grid.add_child(empty)

	_settings().character_changed.connect(_refresh)
	visible = false


func open() -> void:
	_refresh()
	_scroll.scroll_horizontal = 0
	visible = true
	(_cards.values()[0] as Button).grab_focus.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


func _card(id: String) -> Button:
	var item: Dictionary = Outfits.ITEMS[id]
	var card := Button.new()
	card.custom_minimum_size = CARD_SIZE
	card.pressed.connect(func() -> void: _settings().buy(id))
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(box)
	var picture := Outfits.icon(id, [], Outfits.DEFAULT_LETTER, Vector2i(112, 112))
	picture.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(picture)
	for text: String in [item["name"], ""]:
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(label)
	_cards[id] = card
	return card


func _arrow(text: String, direction: int) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(44, 0)
	button.pressed.connect(func() -> void:
		var page := int(CARD_SIZE.x + GAP)
		create_tween().tween_property(_scroll, "scroll_horizontal", _scroll.scroll_horizontal + direction * page, 0.2))
	return button


func _refresh() -> void:
	var settings := _settings()
	var balance: int = settings.coin_balance()
	_balance.text = "Coins: %d" % balance
	for id: String in _cards:
		var card: Button = _cards[id]
		var price_label := card.get_child(0).get_child(2) as Label
		var owned: bool = settings.owned.has(id)
		price_label.text = "Owned" if owned else "%d coins" % Outfits.ITEMS[id]["price"]
		price_label.add_theme_color_override("font_color", Color(0.55, 0.85, 0.55) if owned else Color(1.0, 0.85, 0.35))
		card.disabled = owned or balance < Outfits.ITEMS[id]["price"]


func _settings() -> Node:
	return get_node("/root/Settings")


## The storefront's roof: a striped awning with a scalloped edge.
class Awning extends Control:
	func _draw() -> void:
		var w := size.x
		var h := size.y - 14.0
		var stripes := 12
		var inset := 40.0
		for i in stripes:
			var t0 := float(i) / stripes
			var t1 := float(i + 1) / stripes
			var top0 := inset + t0 * (w - 2.0 * inset)
			var top1 := inset + t1 * (w - 2.0 * inset)
			var color := StoreMenu.AWNING_RED if i % 2 == 0 else Color(0.96, 0.96, 0.96)
			draw_colored_polygon(PackedVector2Array([Vector2(top0, 0), Vector2(top1, 0), Vector2(t1 * w, h), Vector2(t0 * w, h)]), color)
			draw_circle(Vector2((t0 + t1) * 0.5 * w, h), w / stripes * 0.5, color)
		draw_line(Vector2(inset, 0), Vector2(w - inset, 0), Color(0.55, 0.1, 0.12), 4.0)
