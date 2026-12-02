extends SceneTree
## Headless test for the Store and Locker, and level progress (best times, coins per level, the
## level select's checkmarks): the item list, coins counting once, buying (the Store
## only buys), wearing one item per slot (the Locker), colours and the cap letter, masks replacing
## the face and locking the face editor, banking coins in a level, and both screens.
## Run: godot --headless -s res://tests/store_test.gd
## Restores the saved store state when it's done.

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var s := root.get_node("Settings")
	var saved := [s.found_coins.duplicate(), s.coins_spent, s.owned.duplicate(), s.equipped.duplicate(), s.item_colors.duplicate(), s.cap_letter, s.best_times.duplicate()]
	_set_store(s, PackedStringArray(), 0, PackedStringArray(), PackedStringArray())
	s.item_colors = {}

	print("\n== items ==")
	var total_price := 0
	for id: String in Outfits.ITEMS:
		var item: Dictionary = Outfits.ITEMS[id]
		total_price += item["price"]
		_check(item["slot"] in Outfits.SLOTS and item["price"] > 0, "%s has a slot and a price" % id)
		var node := Outfits.build(id)
		_check(node.get_child_count() > 0, "%s builds a model" % id)
		node.free()
	var coins_in_game := 0
	for file in LevelData.list_files():
		coins_in_game += LevelData.load_file(LevelData.path_for(file)).coins.size()
	_check(total_price <= coins_in_game, "everything costs %d, the game has %d coins" % [total_price, coins_in_game])

	print("\n== buying (the Store) ==")
	s.find_coin("a#0")
	s.find_coin("a#0")
	_check(s.coin_balance() == 1, "a coin counts once")
	_check(not s.buy("top_hat"), "can't buy without enough coins")
	for i in 40:
		s.find_coin("b#%d" % i)
	_check(s.buy("top_hat") and s.coin_balance() == 33 and s.owned.has("top_hat"), "bought the top hat (8 coins)")
	_check(not s.equipped.has("top_hat"), "buying doesn't put it on: that's the Locker's job")
	_check(not s.buy("top_hat") and s.coin_balance() == 33, "can't buy it twice")

	print("\n== wearing (the Locker) ==")
	for id in ["cowboy_hat", "tie", "suit", "ninja_mask"]:
		s.buy(id)
	s.wear("hat", "top_hat")
	s.wear("hat", "cowboy_hat")
	_check(s.worn("hat") == "cowboy_hat" and not s.equipped.has("top_hat"), "one hat at a time")
	s.wear("outfit", "tie")
	s.wear("outfit", "suit")
	_check(s.worn("outfit") == "suit", "ties and suits are both outfits: one at a time")
	s.wear("mask", "ninja_mask")
	_check(s.equipped.size() == 3, "a hat, a mask and an outfit together (%s)" % s.equipped)
	s.wear("hat", "viking_hat")
	_check(s.worn("hat") == "cowboy_hat", "can't wear what isn't owned")
	s.wear("hat", "ninja_mask")
	_check(s.worn("hat") == "cowboy_hat", "can't wear an item in the wrong slot")
	s.wear("hat", "")
	_check(s.worn("hat") == "" and s.owned.has("cowboy_hat"), "None takes it off (still owned)")
	_check(s._known_items(["top_hat", "made_up", "top_hat"]) == PackedStringArray(["top_hat"]), "unknown or repeated items in the file are dropped")

	print("\n== colours and the letter ==")
	_check(s.colors_for("suit").size() == 3, "the suit has three colours")
	s.set_item_color("suit", 2, Color.GREEN)
	_check(s.colors_for("suit")[2] == Color.GREEN and s.colors_for("suit")[0] == Outfits.default_colors("suit")[0], "recolouring one part keeps the others")
	s.set_cap_letter("  q ")
	_check(s.cap_letter == "Q", "the cap letter is one capital (%s)" % s.cap_letter)
	s.set_cap_letter("")
	_check(s.cap_letter == Outfits.DEFAULT_LETTER, "an empty letter goes back to the default")
	var cap := Outfits.build("letter_cap", [Color.BLUE], Color.WHITE, "Z")
	var labels := cap.find_children("*", "Label3D", false, false)
	_check(labels.size() == 1 and (labels[0] as Label3D).text == "Z", "the letter cap shows its letter")
	cap.free()

	print("\n== the player wears them ==")
	var player := (load("res://scenes/player.tscn") as PackedScene).instantiate() as Player
	root.add_child(player)
	await process_frame
	var worn := player.get_node("Visual").get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"outfit"))
	_check(worn.size() == s.equipped.size(), "a new player wears what's equipped")
	_check(not player.get_node("Visual/Head/Face").visible, "a mask replaces the face")
	var suit_node := (worn.filter(func(n: Node) -> bool: return n.name == "suit")[0]) as Node3D
	var tie_part := suit_node.get_child(2) as MeshInstance3D
	_check(((tie_part.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_color == Color.GREEN, "the suit wears its chosen tie colour")
	player.apply_look("XD", 0, Color(0.2, 0.4, 0.9))
	player.apply_outfits(PackedStringArray(["ninja_mask"]))
	await process_frame
	var mask := player.get_node("Visual").get_children().filter(func(n: Node) -> bool: return n.is_in_group(&"outfit") and not n.is_queued_for_deletion())[0] as Node3D
	var slit := mask.get_child(1) as MeshInstance3D
	_check(((slit.mesh as PrimitiveMesh).material as StandardMaterial3D).albedo_color == Color(0.2, 0.4, 0.9), "the ninja mask's eye slit shows the body colour")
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
	for i in 3:
		s.find_coin("c#%d" % i)  # 6 coins in all.
	var store := StoreMenu.new()
	root.add_child(store)
	await process_frame
	store.open()
	var cards: Dictionary = store.get("_cards")
	_check(cards.size() == Outfits.ITEMS.size(), "a card per item")
	_check(not (cards["ball_cap"] as Button).disabled and (cards["suit"] as Button).disabled, "affordable items can be bought, the rest are greyed out")
	(cards["ball_cap"] as Button).pressed.emit()
	_check(s.coin_balance() == 3 and s.owned.has("ball_cap") and not s.equipped.has("ball_cap"), "clicking a card buys it, without putting it on")
	_check((cards["ball_cap"] as Button).disabled, "an owned item can't be bought again")
	store.queue_free()

	print("\n== the Locker ==")
	s.owned.append("ninja_mask")
	var character := CharacterMenu.new()
	root.add_child(character)
	await process_frame
	character.open()
	_check(not character.get("_locker").visible, "the Character screen opens on face and colour")
	(character.get("_hanger") as Button).pressed.emit()
	await process_frame
	var locker: VBoxContainer = character.get("_locker")
	_check(locker.visible and locker.get_child(0).get_child_count() == 3, "the hanger button opens the Locker: hat, mask and outfit slots")
	var choices := locker.get_child(2)
	var ball := choices.get_children().filter(func(b: Node) -> bool: return (b as Button).text == "Ball cap")
	_check(ball.size() == 1, "the hat slot offers the hats you own")
	(ball[0] as Button).pressed.emit()
	await process_frame
	_check(s.worn("hat") == "ball_cap", "picking it in the Locker puts it on")
	_check(locker.find_children("*", "ColorPickerButton", true, false).size() == 1, "and offers its colour")
	s.wear("mask", "ninja_mask")
	_check(not character.face_edit.editable and character.rotate_button.disabled, "with a mask on, no making a face")
	s.wear("mask", "")
	_check(character.face_edit.editable and not character.rotate_button.disabled, "mask off: faces are back")
	character.queue_free()

	print("\n== level progress ==")
	s.best_times = {}
	_check(s.record_clear("x.json", 70.5) and s.best_times["x.json"] == 70.5, "a first clear is recorded")
	_check(not s.record_clear("x.json", 80.0) and s.best_times["x.json"] == 70.5, "a slower clear isn't")
	_check(s.record_clear("x.json", 65.25) and s.best_times["x.json"] == 65.25, "a faster one is")
	_check(s.format_time(65.25) == "1:05.25", "times read m:ss.cc (%s)" % s.format_time(65.25))
	s.found_coins = PackedStringArray(["level_02.json#0", "level_02.json#2", "level_20.json#1"])
	_check(s.coins_found_in("level_02.json") == 2 and s.coins_found_in("level_20.json") == 1, "coins found are counted per level")
	var state := root.get_node("GameState")
	state.current_file = "level_01.json"
	state.play_data = LevelData.load_file(LevelData.path_for("level_01.json"))
	var game := (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for i in 30:
		await physics_frame
	game.call("_on_goal_reached")
	_check(s.best_times.has("level_01.json") and absf(s.best_times["level_01.json"] - game.get("play_time")) < 0.001,
		"clearing a level records its time (%s)" % s.best_times.get("level_01.json"))
	var t: float = game.get("play_time")
	for i in 10:
		await physics_frame
	_check(game.get("play_time") == t, "the clock stops once you've won")
	game.queue_free()
	await process_frame
	var select := (load("res://scenes/level_select.tscn") as PackedScene).instantiate()
	root.add_child(select)
	await process_frame
	var checks := select.find_children("*", "TextureRect", true, false).filter(func(n: Node) -> bool: return (n as TextureRect).tooltip_text == "Cleared")
	_check(checks.size() == 1, "the level select ticks the one cleared level (%d)" % checks.size())
	var card_texts := select.find_children("*", "Label", true, false).map(func(n: Node) -> String: return (n as Label).text)
	_check(card_texts.any(func(t2: String) -> bool: return t2.begins_with("Coins 2 / 3   ·   Not cleared yet")), "level 2's card shows its coins")
	select.queue_free()

	_set_store(s, saved[0], saved[1], saved[2], saved[3])
	s.best_times = saved[6]
	s._store("progress", "best_times", saved[6])
	s.item_colors = saved[4]
	s._store("store", "colors", saved[4])
	s.set_cap_letter(saved[5])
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
