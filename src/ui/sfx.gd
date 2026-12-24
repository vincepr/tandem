extends Node
## Plays `assets/sound/<name>.wav` (made by `tools/sound.py`). A few players in turn, so that sounds overlap.

var _players: Array = []
var _next := 0
var _sounds: Dictionary = {}


func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)


func play(id: String, db := 0.0, pitch := 1.0) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not _sounds.has(id):
		var path := "res://assets/sound/%s.wav" % id
		_sounds[id] = load(path) if ResourceLoader.exists(path) else null
	if _sounds[id] == null:
		return
	var p: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _sounds[id]
	p.volume_db = db
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()
