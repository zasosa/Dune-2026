class_name Sound
extends Node
## Sounds, voices and music. Files in the player's own folders come before those of the game:
## user://music is played instead of the game's music, and a file in user://sounds replaces the sound of the same name.

const FILE := "user://settings.cfg"
const MUSIC := "user://music"
const SOUNDS := "user://sounds"
const KINDS := ["ogg", "mp3", "wav", "voc"]
const PIECES := {"menu": ["music_theme"], "game": ["music_erg", "music_iron", "music_spice", "music_raid"]}
const HOUSES := {"i": "atreides", "k": "harkonnen", "v": "ordos", "t": "fremen"}
const EFFECTS := ["shotrifle", "shotcannon", "shotrocket", "shotsonic", "shotplasma", "shotgas", "gas", "thump", "boomsmall", "boomlarge", "infdie", "buildingslam", "creditup", "creditdown", "menuclick", "ackselect", "ackmove", "wormsign", "wormroar", "wind", "shotblade", "shotdart", "leap", "shieldup", "shieldhit", "shimmer"]
const REPLIES := ["soldier_select", "soldier_move", "soldier_attack", "vehicle_select", "vehicle_move", "vehicle_attack", "harvester_select", "harvester_move", "harvester_gather"]
const REPORTS := ["built", "upgraded", "hero_ready", "hero_enemy", "hero_lost", "unit_ready", "harvester_ready", "base_attacked", "harvester_attacked", "unit_lost", "building_lost", "enemy_building", "enemy_beaten", "wormsign", "swallowed", "low_power", "no_credits", "won", "lost"]

var players: Array[AudioStreamPlayer] = []
var tune := AudioStreamPlayer.new()
var mouth := AudioStreamPlayer.new()   ## units answering
var tower := AudioStreamPlayer.new()   ## the announcer
var air := AudioStreamPlayer.new()     ## the wind
var music_level := 0.6
var sound_level := 0.8
var voice_level := 0.8
var fog := true                        ## the same for fog of war
var worms := true                      ## last choice in the menu
var mine: Array[String] = []           ## the player's own music
var swaps := {}                        ## name -> files of the player that replace it
var _last := {}
var _mood := ""
var _list: Array[String] = []
var _queue: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var c := ConfigFile.new()
	if c.load(FILE) == OK:
		music_level = c.get_value("sound", "music", music_level)
		sound_level = c.get_value("sound", "effects", sound_level)
		voice_level = c.get_value("sound", "voices", voice_level)
		worms = c.get_value("battle", "worms", true)
		fog = c.get_value("battle", "fog", true)
		Wind.on = c.get_value("view", "wind", true)
	for p in [tune, mouth, tower, air]:
		add_child(p)
	tune.finished.connect(next)
	tower.finished.connect(_report)
	for i in 14:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_folders()
	scan()
	apply()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():      # files may have been added meanwhile
		var had := mine.duplicate()
		scan()
		if had != mine and _mood != "":
			_list.clear()
			if had.is_empty():
				next()


func apply() -> void:
	tune.volume_db = linear_to_db(maxf(music_level * 0.7, 0.0001))
	var c := ConfigFile.new()
	c.set_value("sound", "music", music_level)
	c.set_value("sound", "effects", sound_level)
	c.set_value("sound", "voices", voice_level)
	c.set_value("battle", "worms", worms)
	c.set_value("battle", "fog", fog)
	c.set_value("view", "wind", Wind.on)
	c.save(FILE)
	if not Wind.on:
		air.stop()


# ---------------------------------------------------------------- the player's own files

func _folders() -> void:
	DirAccess.make_dir_recursive_absolute(MUSIC)
	DirAccess.make_dir_recursive_absolute(SOUNDS)
	var note := FileAccess.open(MUSIC + "/READ ME.txt", FileAccess.WRITE)
	if note:
		note.store_string("Put your own music here: .ogg, .mp3 or .wav files.\nWhile there is music in this folder, the game plays it in random order instead of its own.\n")
	note = FileAccess.open(SOUNDS + "/READ ME.txt", FileAccess.WRITE)
	if note:
		var t := "Put sound files here to replace those of the game: .wav, .ogg, .mp3 or .voc.\nThe name decides which sound is replaced, for example shotcannon.wav or soldier_move.wav.\nFor several versions add a number: soldier_move_1.wav, soldier_move_2.wav. One of them is picked each time.\n\nSounds\n"
		t += "".join(EFFECTS.map(func(n): return "  %s\n" % n))
		t += "\nReplies of your units (put a house in front to change only that house, for example ordos_soldier_move)\n"
		t += "".join(REPLIES.map(func(n): return "  %s\n" % n))
		t += "\nAnnouncer\n" + "".join(REPORTS.map(func(n): return "  announcer_%s\n" % n))
		note.store_string(t)


func scan() -> void:
	mine.clear()
	swaps.clear()
	for f in DirAccess.get_files_at(MUSIC):
		if f.get_extension().to_lower() in ["ogg", "mp3", "wav"]:
			mine.append(MUSIC + "/" + f)
	for f in DirAccess.get_files_at(SOUNDS):
		if f.get_extension().to_lower() in KINDS:
			var n := f.get_basename().to_lower()
			var cut := n.rfind("_")
			if cut > 0 and n.substr(cut + 1).is_valid_int():
				n = n.left(cut)
			swaps.get_or_add(n, []).append(SOUNDS + "/" + f)


## A sound by its name, or a file of the player. Null if it cannot be read.
func _open(path: String) -> AudioStream:
	if path.begins_with("res://"):
		return load(path)
	match path.get_extension().to_lower():
		"ogg": return AudioStreamOggVorbis.load_from_file(path)
		"mp3": return AudioStreamMP3.load_from_file(path)
		"wav": return AudioStreamWAV.load_from_file(path)
		"voc": return voc(FileAccess.get_file_as_bytes(path))
	return null


## Creative Voice files, as used by games of the early nineties: plain 8 bit sound.
static func voc(b: PackedByteArray) -> AudioStreamWAV:
	if b.size() < 26 or b.slice(0, 19).get_string_from_ascii() != "Creative Voice File":
		return null
	var at := b.decode_u16(20)
	var data := PackedByteArray()
	var rate := 11025
	while at + 4 <= b.size() and b[at] != 0:
		var size := b[at + 1] | b[at + 2] << 8 | b[at + 3] << 16
		var from := at + 4
		if b[at] == 1 and from + 2 <= b.size() and b[from + 1] == 0:
			rate = roundi(1000000.0 / (256 - b[from]))
			data.append_array(b.slice(from + 2, from + size))
		elif b[at] == 2:
			data.append_array(b.slice(from, from + size))
		elif b[at] == 9 and from + 12 <= b.size() and b[from + 4] == 8:
			rate = b.decode_u32(from)
			data.append_array(b.slice(from + 12, from + size))
		at = from + size
	if data.is_empty():
		return null
	for i in data.size():
		data[i] = data[i] ^ 0x80               # the engine wants signed samples
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_8_BITS
	s.mix_rate = rate
	s.data = data
	return s


func _find(names: Array) -> AudioStream:
	for n: String in names:
		if swaps.has(n):
			var s := _open(swaps[n].pick_random())
			if s:
				return s
	return null


# ---------------------------------------------------------------- music

func music(mood: String) -> void:
	if _mood == mood:
		return
	_mood = mood
	_list.clear()
	next()


func next() -> void:
	for tries in 8:
		if _list.is_empty():
			_list.assign(mine if not mine.is_empty() else PIECES[_mood].map(func(n): return "res://sounds/%s.ogg" % n))
			_list.shuffle()
			if _list.size() > 1 and _list[0] == _last.get("music", ""):
				_list.append(_list.pop_front())
		var path: String = _list.pop_front()
		var s := _open(path)
		if s:
			_last["music"] = path
			tune.stream = s
			tune.play()
			return


# ---------------------------------------------------------------- voices

## A unit answers. A new answer cuts off the one before.
func reply(house: String, group: String, act: String) -> void:
	var n := "%s_%s" % [group, act]
	if voice_level <= 0.01:
		play("ackselect" if act == "select" else "ackmove")
		return
	var own := _find(["%s_%s" % [HOUSES[house], n], n])
	if own == null:
		var all := range(1, 4).filter(func(i): return ResourceLoader.exists("res://sounds/voice/%s_%s_%d.ogg" % [HOUSES[house], n, i]) and _last.get(n, 0) != i)
		var i: int = all.pick_random()
		_last[n] = i
		own = load("res://sounds/voice/%s_%s_%d.ogg" % [HOUSES[house], n, i])
	mouth.stream = own
	mouth.volume_db = linear_to_db(voice_level * 0.8)
	mouth.play()


## The announcer. Reports wait for each other, and the same one is not repeated within `gap` seconds.
func report(n: String, gap := 5.0) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if voice_level <= 0.01 or n in _queue or now - _last.get("report_" + n, -99.0) < gap or _queue.size() > 2:
		return
	_last["report_" + n] = now
	_queue.append(n)
	if not tower.playing:
		_report()


func _report() -> void:
	if _queue.is_empty():
		return
	var n: String = _queue.pop_front()
	var s := _find(["announcer_" + n])
	tower.stream = s if s else load("res://sounds/voice/announcer_%s.ogg" % n)
	tower.volume_db = linear_to_db(voice_level)
	tower.play()


# ---------------------------------------------------------------- sounds

## Called while a battle runs; `strength` is that of the wind, 0 to 1.
func wind(strength: float) -> void:
	if not air.playing:
		air.stream = _find(["wind"])
		if air.stream == null:
			var s: AudioStreamOggVorbis = load("res://sounds/wind.ogg")
			s.loop = true
			air.stream = s
		air.play()                             # starts again here when it ends
	air.volume_db = linear_to_db(maxf(sound_level * (0.10 + 0.30 * strength) * smoothstep(0.0, 0.35, strength), 0.0001))
	air.pitch_scale = 0.9 + 0.2 * strength


func calm() -> void:
	air.stop()
	_queue.clear()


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
			var own := _find([sound_name])
			p.stream = own if own else load("res://sounds/%s.ogg" % sound_name)
			p.volume_db = linear_to_db(sound_level * (1.0 - far) * 0.8)
			p.pitch_scale = randf_range(0.94, 1.06)
			p.play()
			return
