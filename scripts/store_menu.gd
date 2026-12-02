class_name StoreMenu
extends CharacterMenu
## The Store, opened from the main menu: spend coins on hats and outfits (see Outfits). Coins
## count once each, the first time they're collected. Buying an item puts it on; click an owned
## item to put it on or take it off (one per slot). Uses the Character screen's live preview.

var _balance: Label
var _item_buttons: Dictionary = {}  # Item id -> Button.


func _title() -> String:
	return "Store"


func open() -> void:
	_refresh()
	visible = true
	(_item_buttons.values()[0] as Button).grab_focus.call_deferred()


func _build_controls() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_balance = _heading("")
	_balance.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	box.add_child(_balance)
	box.add_child(_note("Each coin counts once, the first time you collect it. Click something you own to put it on or take it off."))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for id: String in Outfits.ITEMS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(140, 64)
		button.pressed.connect(func() -> void: _press(id))
		grid.add_child(button)
		_item_buttons[id] = button
	return box


func _press(id: String) -> void:
	var settings := _settings()
	if settings.owned.has(id):
		settings.toggle_wear(id)
	else:
		settings.buy(id)


func _refresh() -> void:
	var settings := _settings()
	_balance.text = "Coins: %d" % settings.coin_balance()
	for id: String in _item_buttons:
		var item: Dictionary = Outfits.ITEMS[id]
		var button: Button = _item_buttons[id]
		var state: String
		if settings.equipped.has(id):
			state = "Wearing"
		elif settings.owned.has(id):
			state = "Owned"
		else:
			state = "%d coins" % item["price"]
		button.text = "%s\n%s" % [item["name"], state]
		button.disabled = not settings.owned.has(id) and settings.coin_balance() < item["price"]
	if _preview != null:
		_preview.apply_look(settings.face, settings.face_turns, settings.player_color)
		_preview.apply_outfits(settings.equipped)
