extends Node
## Autoload that remembers which level is being played or edited, and moves between screens.

const MAIN_MENU_SCENE: String = "res://scenes/main_menu.tscn"
const LEVEL_SELECT_SCENE: String = "res://scenes/level_select.tscn"
const GAME_SCENE: String = "res://scenes/main.tscn"
const EDITOR_SCENE: String = "res://scenes/level_editor.tscn"

## File name of the level being played or edited, e.g. "level_02.json".
var current_file: String = ""
## The level to play. For a playtest this is the editor's unsaved version.
var play_data: LevelData
## True while playtesting from the editor (the game offers "back to editor" instead of the menu).
var playtesting: bool = false
## The editor's in-progress level, kept across a playtest so unsaved changes survive.
var editor_data: LevelData
var editor_dirty: bool = false
## The editor's camera, kept across a playtest so you come back to the same view.
var editor_view: Dictionary = {}
## The editor's undo and redo history (see level_editor.gd), kept across a playtest too.
var editor_undo: Array[Dictionary] = []
var editor_redo: Array[Dictionary] = []


func level_number(file_name: String) -> int:
	var index := LevelData.list_files().find(file_name)
	return index + 1 if index >= 0 else LevelData.list_files().size() + 1


## The level after the current one, or "" if this was the last.
func next_file() -> String:
	var files := LevelData.list_files()
	var index := files.find(current_file)
	return files[index + 1] if index >= 0 and index + 1 < files.size() else ""


func play(file_name: String) -> void:
	current_file = file_name
	play_data = LevelData.load_file(LevelData.path_for(file_name))
	playtesting = false
	editor_data = null
	_go(GAME_SCENE)


func playtest(data: LevelData, dirty: bool) -> void:
	editor_data = data
	editor_dirty = dirty
	play_data = data
	playtesting = true
	_go(GAME_SCENE)


func edit(file_name: String, data: LevelData = null) -> void:
	current_file = file_name
	editor_data = data if data != null else LevelData.load_file(LevelData.path_for(file_name))
	editor_dirty = data != null
	editor_view = {}
	editor_undo.clear()
	editor_redo.clear()
	playtesting = false
	_go(EDITOR_SCENE)


func back_to_editor() -> void:
	playtesting = false
	_go(EDITOR_SCENE)


func to_level_select() -> void:
	playtesting = false
	editor_data = null
	editor_undo.clear()
	editor_redo.clear()
	_go(LEVEL_SELECT_SCENE)


func to_main_menu() -> void:
	playtesting = false
	editor_data = null
	editor_undo.clear()
	editor_redo.clear()
	_go(MAIN_MENU_SCENE)


func _go(scene: String) -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file.call_deferred(scene)
