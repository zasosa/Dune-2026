extends SceneTree
## The player's own files: music, replacements by name, old .voc files, and all recorded lines are there.

func _initialize() -> void:
	var bad := []
	var s := Sound.new()
	root.add_child(s)
	await process_frame
	for h in Sound.HOUSES.values():
		for n in Sound.REPLIES:
			if not ResourceLoader.exists("res://sounds/voice/%s_%s_1.ogg" % [h, n]):
				bad.append("no line %s %s" % [h, n])
	for n in Sound.REPORTS:
		if not ResourceLoader.exists("res://sounds/voice/announcer_%s.ogg" % n):
			bad.append("no report " + n)
	for n in Sound.EFFECTS:
		if not ResourceLoader.exists("res://sounds/%s.ogg" % n):
			bad.append("no sound " + n)
	var pcm := PackedByteArray()
	for i in 4000:
		pcm.append(128 + int(90 * sin(i * 0.3)))
	var v := "Creative Voice File".to_ascii_buffer()
	v.append_array([0x1a, 26, 0, 10, 1, 0x29, 0x11, 1, 0xA2, 0x0F, 0, 165, 0])
	v.append_array(pcm)
	v.append(0)
	var w := AudioStreamWAV.new()
	w.mix_rate = 11025
	w.data = pcm
	FileAccess.open(Sound.SOUNDS + "/zz_test_1.voc", FileAccess.WRITE).store_buffer(v)
	w.save_to_wav(Sound.SOUNDS + "/ordos_zz.wav")
	w.save_to_wav(Sound.MUSIC + "/zz test.wav")
	DirAccess.copy_absolute("res://sounds/menuclick.ogg", Sound.MUSIC + "/zz test.ogg") if FileAccess.file_exists("res://sounds/menuclick.ogg") else null
	s.scan()
	var old := s._find(["zz_test"]) as AudioStreamWAV
	if old == null or old.data.size() != 4000 or absi(old.mix_rate - 10989) > 2:
		bad.append("voc not read")
	if s._find(["ordos_zz"]) == null:
		bad.append("replacement not found")
	if s.mine.is_empty():
		bad.append("own music not found")
	s.music("game")
	if s.tune.stream == null or not str(s._last.music).begins_with("user://"):
		bad.append("own music is not played")
	for f in [Sound.SOUNDS + "/zz_test_1.voc", Sound.SOUNDS + "/ordos_zz.wav", Sound.MUSIC + "/zz test.wav", Sound.MUSIC + "/zz test.ogg"]:
		DirAccess.remove_absolute(f)
	s.scan()
	s._list.clear()
	s.next()
	if not str(s._last.music).begins_with("res://"):
		bad.append("the game's own music does not come back")
	s.reply("v", "soldier", "move")
	s.report("built")
	print("FAIL sounds: ", bad) if not bad.is_empty() else print("ok   sounds")
	quit(0 if bad.is_empty() else 1)
