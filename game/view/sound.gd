class_name Sound
extends Node

const FILE := "user://settings.cfg"
var players: Array[AudioStreamPlayer] = []
var tune := AudioStreamPlayer.new()
var music_level := 0.6
var sound_level := 0.8
var worms := true                      ## last choice in the menu
var _last := {}
var air := AudioStreamPlayer.new()     ## the wind


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		music_level = c.get_value("sound", "music", music_level)
		sound_level = c.get_value("sound", "effects", sound_level)
		worms = c.get_value("battle", "worms", true)
		Wind.on = c.get_value("view", "wind", true)
	add_child(tune)
	add_child(air)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	apply()


func apply() -> void:
	tune.volume_db = linear_to_db(maxf(music_level * 0.7, 0.0001))
	var c := ConfigFile.new()
	c.set_value("sound", "music", music_level)
	c.set_value("sound", "effects", sound_level)
	c.set_value("battle", "worms", worms)
	c.set_value("view", "wind", Wind.on)
	c.save(FILE)
	if not Wind.on:
		air.stop()


func music(track: String) -> void:
	var s: AudioStreamOggVorbis = load("res://sounds/%s.ogg" % track)
	s.loop = true
	if tune.stream != s:
		tune.stream = s
		tune.play()


## Called while a battle runs; `strength` is that of the wind, 0 to 1.
func wind(strength: float) -> void:
	if air.stream == null:
		air.stream = load("res://sounds/wind.ogg")
		air.stream.loop = true
	if not air.playing:
		air.play()
	air.volume_db = linear_to_db(maxf(sound_level * (0.10 + 0.30 * strength) * smoothstep(0.0, 0.35, strength), 0.0001))
	air.pitch_scale = 0.9 + 0.2 * strength


func calm() -> void:
	air.stop()


## `far` is how far off screen the sound is, 0 to 1.
func play(sound_name: String, far := 0.0, gap := 0.06) -> void:
	if sound_name == "" or far >= 1.0 or sound_level <= 0.01:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last.get(sound_name, -9.0) < gap:
		return
	_last[sound_name] = now
	for p in players:
		if not p.playing:
			p.stream = load("res://sounds/%s.ogg" % sound_name)
			p.volume_db = linear_to_db(sound_level * (1.0 - far) * 0.8)
			p.pitch_scale = randf_range(0.94, 1.06)
			p.play()
			return
