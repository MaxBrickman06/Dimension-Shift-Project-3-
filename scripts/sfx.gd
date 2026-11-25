extends Node
## Autoload that plays the game's sounds (all made by tools/make_sounds.py, see sounds/).
##
## - play("coin") plays a one-shot sound effect (from a small pool, so they can overlap).
## - The ambient wind and the background music loop all the time, on every screen.
## - Looping sounds that follow something (ice sliding, moving platforms) are made with
##   loop_player() / loop_player_3d() and kept by whoever uses them.
##
## Every sound effect goes through the "SFX" audio bus and the music through "Music", so the
## Sound effects and Music sliders in Settings control all of them (Settings makes the buses).

const SFX_BUS: String = "SFX"
const MUSIC_BUS: String = "Music"
## Sounds that loop rather than play once.
const LOOPING: Array[String] = ["wind", "platform_hum", "ice_slide", "music_floating_islands"]
## How many one-shot sounds can play at once.
const POOL_SIZE: int = 10
## Ambient wind and music sit well under the sound effects.
const WIND_DB: float = -15.0
const MUSIC_DB: float = -11.0

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _next: int = 0
var wind: AudioStreamPlayer
var music: AudioStreamPlayer
## The names of the latest one-shot sounds played, newest last (for tests).
var played: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # Keep the wind and music going while paused.
	for i in POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.bus = SFX_BUS
		add_child(player)
		_pool.append(player)
	wind = loop_player("wind", WIND_DB)
	add_child(wind)
	wind.play()
	music = loop_player("music_floating_islands", MUSIC_DB, MUSIC_BUS)
	add_child(music)
	music.play()


## The sound called `sound_name` (sounds/<name>.ogg), loaded once. Looping ones loop.
func stream(sound_name: String) -> AudioStream:
	if not _streams.has(sound_name):
		var s := load("res://sounds/%s.ogg" % sound_name) as AudioStream
		if s is AudioStreamOggVorbis and LOOPING.has(sound_name):
			(s as AudioStreamOggVorbis).loop = true
		_streams[sound_name] = s
	return _streams[sound_name]


## Plays a one-shot sound effect. `pitch_jitter` varies the pitch a little each time, so
## repeated sounds (steps, jumps) don't sound mechanical.
func play(sound_name: String, volume_db: float = 0.0, pitch: float = 1.0, pitch_jitter: float = 0.0) -> void:
	var player := _pool[_next]
	_next = (_next + 1) % _pool.size()
	player.stream = stream(sound_name)
	player.volume_db = volume_db
	player.pitch_scale = pitch * (1.0 + randf_range(-pitch_jitter, pitch_jitter))
	player.play()
	played.append(sound_name)
	if played.size() > 32:
		played.pop_front()


## A looping sound on the SFX bus (or `bus`), not yet added to the tree or playing.
func loop_player(sound_name: String, volume_db: float = 0.0, bus: String = SFX_BUS) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream(sound_name)
	player.volume_db = volume_db
	player.bus = bus
	return player


## A looping sound that comes from a place in the level (louder up close), on the SFX bus.
func loop_player_3d(sound_name: String, volume_db: float = 0.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(sound_name)
	player.volume_db = volume_db
	player.bus = SFX_BUS
	player.unit_size = 4.0
	player.max_distance = 30.0
	return player
