extends SceneTree
## Headless test for the Store: the item list, coins counting once, buying, wearing (one per
## slot), the player's outfit models, banking coins in a level, and the Store screen.
## Run: godot --headless -s res://tests/store_test.gd
## Restores the saved store state when it's done.

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var s := root.get_node("Settings")
	var saved := [s.found_coins.duplicate(), s.coins_spent, s.owned.duplicate(), s.equipped.duplicate()]
	_set_store(s, PackedStringArray(), 0, PackedStringArray(), PackedStringArray())

	print("\n== items ==")
	var total_price := 0
	for id: String in Outfits.ITEMS:
		var item: Dictionary = Outfits.ITEMS[id]
		total_price += item["price"]
		_check(item["slot"] in ["hat", "outfit", "mask"] and item["price"] > 0, "%s has a slot and a price" % id)
		var node := Outfits.build(id)
		_check(node.get_child_count() > 0, "%s builds a model" % id)
		node.free()
	var coins_in_game := 0
	for file in LevelData.list_files():
		coins_in_game += LevelData.load_file(LevelData.path_for(file)).coins.size()
	_check(total_price <= coins_in_game, "everything costs %d, the game has %d coins" % [total_price, coins_in_game])

	print("\n== coins and buying ==")
	s.find_coin("a#0")
	s.find_coin("a#0")
	_check(s.coin_balance() == 1, "a coin counts once")
	_check(not s.buy("top_hat"), "can't buy without enough coins")
	for i in 30:
		s.find_coin("b#%d" % i)
	_check(s.buy("top_hat") and s.coin_balance() == 23 and s.equipped.has("top_hat"), "bought the top hat: paid and wearing it")
	_check(not s.buy("top_hat") and s.coin_balance() == 23, "can't buy it twice")
	s.buy("cowboy_hat")
	_check(s.equipped.has("cowboy_hat") and not s.equipped.has("top_hat"), "one hat at a time")
	s.buy("tie")
	_check(s.equipped.has("tie") and s.equipped.has("cowboy_hat"), "a tie and a hat together")
	s.buy("bowtie")
	_check(s.equipped.has("bowtie") and not s.equipped.has("tie"), "ties are outfits: one at a time")
	s.buy("domino_mask")
	_check(s.equipped.size() == 3, "a hat, an outfit and a mask together (%s)" % s.equipped)
	s.toggle_wear("tie")
	s.toggle_wear("tie")
	_check(not s.equipped.has("tie") and s.owned.has("tie"), "took the tie off (still owned)")
	s.toggle_wear("viking_hat")
	_check(not s.equipped.has("viking_hat"), "can't wear what isn't owned")
	_check(s._known_items(["top_hat", "made_up", "top_hat"]) == PackedStringArray(["top_hat"]), "unknown or repeated items in the file are dropped")

	print("\n== the player wears them ==")
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	root.add_child(player)
	await process_frame
	_check(player.get_node("Visual").get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"outfit")).size() == s.equipped.size(), "a new player wears what's equipped")
	player.apply_outfits(PackedStringArray(["viking_hat", "hero_cape", "ninja_mask"]))
	await process_frame
	var worn := player.get_node("Visual").get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"outfit"))
	_check(worn.size() == 3, "changing the outfit replaces it (%d items)" % worn.size())
	_check(not player.get_node("Visual/Head/Face").visible, "a mask replaces the face")
	player.apply_outfits(PackedStringArray(["viking_hat"]))
	_check(player.get_node("Visual/Head/Face").visible, "the face is back without a mask")
	player.queue_free()

	print("\n== coins in a level ==")
	_set_store(s, PackedStringArray(), 0, PackedStringArray(), PackedStringArray())
	for playtest in [false, true]:
		var state := root.get_node("GameState")
		state.current_file = "level_01.json"
		state.play_data = LevelData.load_file(LevelData.path_for("level_01.json"))
		state.playtesting = playtest
		var main := (load("res://scenes/main.tscn") as PackedScene).instantiate()
		root.add_child(main)
		await process_frame
		await process_frame
		for coin: Coin in main.level.find_children("*", "Coin", false, false):
			coin.collect()
		await process_frame
		if playtest:
			_check(s.found_coins.size() == 3, "playtesting doesn't count coins")
		else:
			_check(s.found_coins == PackedStringArray(["level_01.json#0", "level_01.json#1", "level_01.json#2"]), "level 1's coins are counted (%s)" % s.found_coins)
		state.playtesting = false
		main.queue_free()
		await process_frame
		await process_frame

	print("\n== the Store screen ==")
	for i in 10:
		s.find_coin("c#%d" % i)  # 13 coins in all.
	var store := StoreMenu.new()
	root.add_child(store)
	await process_frame
	store.open()
	var buttons: Dictionary = store.get("_item_buttons")
	_check(buttons.size() == Outfits.ITEMS.size(), "a button per item")
	_check(not (buttons["tie"] as Button).disabled and (buttons["hero_cape"] as Button).disabled, "affordable items can be bought, the rest are greyed out")
	(buttons["tie"] as Button).pressed.emit()
	_check(s.coin_balance() == 9 and s.equipped.has("tie"), "clicking an item buys it and puts it on")
	_check((buttons["tie"] as Button).text.ends_with("Wearing"), "and shows it's worn")
	store.queue_free()

	print("\n== a mask locks the face editor ==")
	var character := CharacterMenu.new()
	root.add_child(character)
	await process_frame
	s.owned.append("ninja_mask")
	s.toggle_wear("ninja_mask")
	character.open()
	_check(not character.face_edit.editable and character.rotate_button.disabled, "with a mask on, no making a face")
	s.toggle_wear("ninja_mask")
	_check(character.face_edit.editable and not character.rotate_button.disabled, "mask off: faces are back")
	character.queue_free()

	_set_store(s, saved[0], saved[1], saved[2], saved[3])
	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


## Sets (and saves) the store state.
func _set_store(s: Node, found: PackedStringArray, spent: int, owned: PackedStringArray, equipped: PackedStringArray) -> void:
	s.found_coins = found
	s.coins_spent = spent
	s.owned = owned
	s.equipped = equipped
	for pair in [["found_coins", found], ["spent", spent], ["owned", owned], ["equipped", equipped]]:
		s._store("store", pair[0], pair[1])


func _check(ok: bool, what: String) -> void:
	print("  %s %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		failures += 1
