extends SceneTree
## Tests fullscreen in a real window: it switches the window mode, and when the game is embedded
## in the editor's Game tab it leaves the window alone and shows a notice instead.
## Run (needs a real window, e.g. xvfb-run): godot -s res://tests/fullscreen_test.gd

var failures: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var settings := root.get_node("Settings")
	settings.set_fullscreen(false)
	await _frames(5)

	settings.toggle_fullscreen()
	await _frames(5)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN, "in its own window, F11 goes fullscreen")
	_check(settings.is_fullscreen(), "and reports it")
	settings.toggle_fullscreen()
	await _frames(5)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "and back to windowed")

	settings.simulate_embedded = true
	var changed := [false]
	settings.fullscreen_changed.connect(func(_on: bool) -> void: changed[0] = true)
	settings.toggle_fullscreen()
	await _frames(5)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "embedded in the editor, the window isn't touched")
	_check(not changed[0] and not settings.is_fullscreen(), "and the setting doesn't flip")
	var notice: Label = settings.get("_notice")
	_check(notice.modulate.a > 0.9 and notice.text.contains("Embed Game on Next Play"), "a notice explains how to get a real window")
	var f11 := InputEventKey.new()
	f11.physical_keycode = KEY_F11
	f11.pressed = true
	root.push_input(f11)
	await _frames(3)
	_check(DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED, "pressing F11 while embedded is handled the same way")
	settings.simulate_embedded = false

	print("\n=== %s: %d failure(s) ===" % ["PASS" if failures == 0 else "FAIL", failures])
	quit(1 if failures > 0 else 0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		failures += 1
