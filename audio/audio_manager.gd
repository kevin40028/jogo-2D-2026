extends Node
## Catálogo central de áudio; os arquivos de exemplo podem ser adicionados depois.

const POOL_SIZE: int = 12
const SETTINGS_PATH: String = "user://audio.cfg"
const SFX_CATALOG: Dictionary = {
	"player_jump": "res://audio/sfx/player/jump.ogg",
	"player_attack": "res://audio/sfx/player/attack.ogg",
	"player_damage": "res://audio/sfx/player/damage.ogg",
	"player_death": "res://audio/sfx/player/death.ogg",
	"enemy_attack": "res://audio/sfx/enemies/attack.ogg",
	"enemy_damage": "res://audio/sfx/enemies/damage.ogg",
	"enemy_death": "res://audio/sfx/enemies/death.ogg",
	"world_interaction": "res://audio/sfx/world/interaction.ogg",
}
const MUSIC_CATALOG: Dictionary = {
	"menu": "res://audio/music/menu.ogg",
	"level_1": "res://audio/music/level_1.ogg",
}

var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _sfx_index: int = 0
var _music_streams: Dictionary = {}

func _ready() -> void:
	for i: int in range(POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		add_child(player)
		_players.append(player)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_load_volumes()

func play_sfx(name: String) -> void:
	var path: String = str(SFX_CATALOG.get(name, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("SFX ausente ou não catalogado: %s" % name)
		return
	var player := _players[_sfx_index]
	_sfx_index = (_sfx_index + 1) % _players.size()
	player.stream = load(path) as AudioStream
	player.play()

func play_music(name: String) -> void:
	var path: String = str(MUSIC_CATALOG.get(name, ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("Música ausente ou não catalogada: %s" % name)
		return
	if _music_streams.has(name):
		_music_player.stream = _music_streams[name] as AudioStream
	else:
		var stream := load(path) as AudioStream
		_music_streams[name] = stream
		_music_player.stream = stream
	_music_player.play()

func stop_music() -> void:
	_music_player.stop()

func set_bus_volume(bus_name: String, linear_volume: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		push_warning("Barramento de áudio desconhecido: %s" % bus_name)
		return
	var volume: float = clampf(linear_volume, 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	_save_volumes()

func _save_volumes() -> void:
	var config := ConfigFile.new()
	for bus_name: String in ["Master", "Music", "SFX"]:
		var index := AudioServer.get_bus_index(bus_name)
		if index >= 0:
			config.set_value("volume", bus_name, db_to_linear(AudioServer.get_bus_volume_db(index)))
	config.save(SETTINGS_PATH)

func _load_volumes() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	for bus_name: String in ["Master", "Music", "SFX"]:
		if config.has_section_key("volume", bus_name):
			set_bus_volume(bus_name, float(config.get_value("volume", bus_name)))
