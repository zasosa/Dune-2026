class_name Hud
extends CanvasLayer

const WIDTH := 330.0

var game: Game
var root := Control.new()
var bar := PanelContainer.new()
var credits := Look.label("", 34, Look.GOLD, true)
var power := Look.label("", 19)
var power_bar := ProgressBar.new()
var radar := RadarMap.new()
var tabs := {}
var pages := {}
var tab := "buildings"
var info_title := Look.label("", 22, Look.GOLD)
var info_text := Look.label("", 19)
var about_room := Control.new()
var fitted := ""
var over_kind := ""
var feed := VBoxContainer.new()
var clock := Look.label("", 20, Look.DIM)
var tools := {}
var curtain: Control
var _shown := 0.0
var _tool_shown := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.theme = Look.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var ground := StyleBoxEmpty.new()
	ground.set_content_margin_all(11)
	bar.add_theme_stylebox_override("panel", ground)
	bar.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	bar.draw.connect(func():
		var t := Art.texture("panel/%s_panel" % game.me.house)
		bar.draw_texture_rect_region(t, Rect2(Vector2.ZERO, bar.size), Rect2(0, 0, t.get_width(), bar.size.y * 2.0))
		bar.draw_rect(Rect2(-5, 0, 5, bar.size.y), Color(0, 0, 0, 0.22)))
	bar.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	bar.offset_left = -WIDTH
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(bar)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	bar.add_child(v)

	var top := HBoxContainer.new()
	var house := Look.label(Catalog.HOUSES[game.me.house].name, 26, Catalog.HOUSES[game.me.house].color, true)
	house.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(house)
	top.add_child(credits)
	v.add_child(_inset(top))
	power_bar.show_percentage = false
	power_bar.custom_minimum_size.y = 7
	power_bar.add_theme_stylebox_override("background", Look.box(Look.INK, Look.EDGE, 1, 2, 0))
	v.add_child(_inset(power))
	v.add_child(_inset(power_bar))
	radar.game = game
	radar.custom_minimum_size = Vector2(0, 152)
	var rim := Control.new()
	rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rim.draw.connect(func(): rim.draw_texture_rect(Art.texture("panel/%s_radar" % game.me.house), Rect2(-11, -11, 330, 174), false))
	radar.add_child(rim)
	var around := MarginContainer.new()
	around.add_theme_constant_override("margin_top", 8)
	around.add_theme_constant_override("margin_bottom", 9)
	around.add_child(radar)
	v.add_child(around)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	for t in [["buildings", "Buildings", Catalog.BUILD_MENU + ["level2"]], ["units", "Units", game.world.unit_menu(game.me).filter(func(k): return not Catalog.flies(k, game.me.house))], ["air", "Air", game.world.unit_menu(game.me).filter(func(k): return Catalog.flies(k, game.me.house))]]:
		var b := Look.button(t[1], func(): open_tab(t[0]); game.sound.play("menuclick"), 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_stretch_ratio = {"buildings": 1.5, "units": 1.0, "air": 0.8}[t[0]]
		row.add_child(b)
		tabs[t[0]] = b
		var g := GridContainer.new()
		g.columns = 3 if t[0] == "buildings" else 2
		g.add_theme_constant_override("h_separation", 6)
		g.add_theme_constant_override("v_separation", 6)
		for kind: String in t[2]:
			var c := BuildCard.new()
			c.setup(kind, game.me, game.world)
			c.picked.connect(game.pick)
			c.dropped.connect(game.unpick)
			c.hovered.connect(func(k): over_kind = k)
			g.add_child(c)
		var page := VBoxContainer.new()
		page.add_theme_constant_override("separation", 6)
		page.add_child(g)
		if t[0] == "buildings" and Catalog.paves(game.me.house):
			page.add_child(_slabs())
		v.add_child(page)
		pages[t[0]] = page
	var about := VBoxContainer.new()
	about.add_theme_constant_override("separation", 0)
	about.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_text.custom_minimum_size.x = WIDTH - 40
	about.add_child(info_title)
	about.add_child(info_text)
	# The text gets the room that is left and never pushes the buttons below it off the screen.
	about_room.clip_contents = true
	about_room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	about_room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	about.set_anchors_preset(Control.PRESET_FULL_RECT)
	about_room.add_child(about)
	about_room.resized.connect(_fit_text)
	var about_ := _inset(about_room)
	about_.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(about_)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 6)
	v.add_child(row2)
	for t in [["repair", "Repair"], ["sell", "Sell"], ["menu", "Menu"]]:
		var b := Look.button(t[1], _tool.bind(t[0]), 21)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		PaintedFrame.dress(b, game.me.house)
		row2.add_child(b)
		tools[t[0]] = b

	feed.position = Vector2(20, 14)
	feed.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(feed)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", Look.box(Color(0.07, 0.045, 0.04, 0.62), Color(1, 0.85, 0.6, 0.12), 1, 5, 8))
	plate.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	plate.offset_left = 14
	plate.offset_bottom = -12
	plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock.add_theme_color_override("font_color", Look.CREAM)
	plate.add_child(clock)
	root.add_child(plate)
	var power_button := PowerButton.new()
	power_button.game = game
	root.add_child(power_button)
	open_tab("buildings")
	_shown = game.me.credits


## Text keeps clear of the painted rails.
func _inset(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 8)
	m.add_theme_constant_override("margin_right", 8)
	m.add_child(c)
	return m


func _slabs() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for kind: String in Catalog.SLAB_MENU:
		var c := BuildCard.new()
		c.setup(kind, game.me, game.world)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.picked.connect(game.pick)
		c.dropped.connect(game.unpick)
		c.hovered.connect(func(k): over_kind = k)
		row.add_child(c)
	return row


func open_tab(which: String) -> void:
	tab = which
	for t: String in pages:
		pages[t].visible = t == which
		tabs[t].add_theme_color_override("font_color", Color.WHITE if t == which else Look.DIM.lightened(0.25))
		PaintedFrame.dress(tabs[t], game.me.house, t == which)


func covers(p: Vector2) -> bool:
	return curtain != null or p.x > root.size.x - WIDTH


func _tool(which: String) -> void:
	game.sound.play("menuclick")
	if which == "menu":
		show_pause()
		return
	game.placing = ""
	game.tool = "" if game.tool == which else which


func _process(dt: float) -> void:
	_shown = lerpf(_shown, game.me.credits, 1.0 - exp(-9.0 * dt))
	if absf(_shown - game.me.credits) < 1.0:
		_shown = game.me.credits
	credits.text = "%d" % roundi(_shown)
	var made := game.me.made
	var used := game.me.used
	power.text = "Power  %d used of %d%s" % [used, made, "   LOW: work is slower" if game.me.low_power() else ""]
	power.add_theme_color_override("font_color", Look.BAD if game.me.low_power() else Look.CREAM)
	power_bar.max_value = maxf(maxf(made, used), 1.0)
	power_bar.value = used
	power_bar.add_theme_stylebox_override("fill", Look.box(Look.BAD if game.me.low_power() else Color("7fce5a"), Color.TRANSPARENT, 0, 2, 0))
	clock.text = "%d:%02d   %s difficulty" % [int(game.world.time) / 60, int(game.world.time) % 60, Opponent.LEVELS[game.level].title]
	for t in ["repair", "sell"]:
		if game.tool != _tool_shown:
			PaintedFrame.dress(tools[t], game.me.house, game.tool == t)
	_tool_shown = game.tool
	_describe()
	if fitted != info_text.text:
		_fit_text()


func _describe() -> void:
	if over_kind != "":
		var d := Catalog.info(over_kind, game.me.house)
		info_title.text = "%s, %d credits" % [d.name, d.cost]
		var extra := ""
		if d.has("power") and d.power != 0:
			extra = " Makes %d power." % d.power if d.power > 0 and not d.text.contains("power") else (" Uses %d power." % -d.power if d.power < 0 else "")
		var need := game.world.missing(game.me, over_kind)
		info_text.text = Catalog.text(over_kind, game.me.house) + extra if need.is_empty() else "Needs %s first." % " and ".join(need.map(func(k): return Catalog.title(k)))
		return
	var one: RefCounted = game.selected[0] if game.selected.size() == 1 else (game.chosen if game.selected.is_empty() else null)
	if one:
		info_title.text = one.def.name + ("" if one.side == game.me else " (%s)" % Catalog.HOUSES[one.side.house].name)
		info_text.text = "Health %d of %d" % [ceili(one.hp), one.max_hp()]
		if one is Building and not game.world.sight.sees_building(game.me, one):
			info_text.text = "Out of sight"
		elif one is Unit and one.kind == "harvester" and one.side == game.me:
			info_text.text += "\nLoad %d%%. %s" % [int(one.cargo), {"seek": "Looking for spice", "go": "On its way to the spice", "fill": "Harvesting", "return": "Going back", "wait": "Waiting for a free refinery", "dock": "Going to the refinery", "unload": "Unloading", "flee": "Waiting for the worm to leave"}[one.job] if one.order == Unit.Order.HARVEST else "Right click spice to harvest"]
			if one.carried:
				info_text.text = info_text.text.get_slice("\n", 0) + "\nLoad %d%%. Under a carryall" % int(one.cargo)
		elif one is Unit and one.def.traits.has("calls_worm") and one.side == game.me:
			info_text.text += "\nBeating for %d more seconds" % ceili(one.planted) if one.planted > 0.0 else "\nClick it again or press D to plant it in open sand."
		elif Heroes.is_hero(one) and one.side == game.me:
			if game.world.heroes.power_of(one) != "disguise":
				info_text.text += "\n%s: %s. Press Q" % [PowerButton.NAMES[game.world.heroes.power_of(one)], PowerButton.state(one).to_lower()]
			else:
				info_text.text += "\n" + ("Can enter a building in %d s" % ceili(one.door_wait) if one.door_wait > 0.0 else "Right click an enemy building to slip in")
		elif one is Unit and one.gassed > 0.0:
			info_text.text += "\nUnder gas for %d more seconds" % ceili(one.gassed)
		elif one is Unit and one.side == game.me and one.def.traits.has("hidden_beyond"):
			info_text.text += "\nHidden" if one.hides() and one.seen_by.is_empty() else "\nSeen by the enemy"
		elif one is Aircraft and one.side == game.me:
			if one.max_ammo() > 0:
				info_text.text += "\nRockets %d of %d. %s" % [one.ammo, one.max_ammo(), "On its pad" if one.state == Aircraft.State.PAD else "Flying home to reload" if one.home else "No free landing pad" if one.ammo == 0 else "Right click the Airfield to land"]
			else:
				info_text.text += "\n" + ("Carrying a harvester" if one.carrying() else "Flying to a harvester" if one.load else "Waits for a harvester with a long way to go")
		elif one is Building and one.kind == "yard":
			info_text.text += "\nLevel %d" % one.side.level
		elif one is Building and one.side == game.me and one.kind == "airfield":
			info_text.text += "\n%d of 4 pads free. Right click the ground to set where new aircraft gather." % one.pads.count(null)
		elif one is Building and one.side == game.me and one.kind in ["barracks", "works"]:
			info_text.text += "\nRight click the ground to set where new units gather."
	elif game.selected.size() > 1:
		var n := {}
		for u in game.selected:
			n[u.def.name] = n.get(u.def.name, 0) + 1
		info_title.text = "%d units" % game.selected.size()
		var parts: Array[String] = []
		for k: String in n:
			parts.append("%d x %s" % [n[k], k])
		info_text.text = ", ".join(parts)
	else:
		info_title.text = ""
		info_text.text = ""


func say(text: String, seconds := 3.5, bad := false) -> void:
	for c in feed.get_children():
		if c.get_meta("text", "") == text:
			feed.remove_child(c)
			c.queue_free()
	var l := PanelContainer.new()
	var plate := Look.box(Color(0.07, 0.045, 0.04, 0.66), Look.BAD if bad else Look.GOLD, 0, 4, 6)
	plate.border_width_left = 4
	plate.content_margin_left = 14
	plate.content_margin_right = 16
	l.add_theme_stylebox_override("panel", plate)
	l.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.set_meta("text", text)
	l.add_child(Look.label(text, 25, Look.BAD if bad else Look.CREAM))
	feed.add_child(l)
	while feed.get_child_count() > 6:
		var old := feed.get_child(0)
		feed.remove_child(old)
		old.queue_free()
	var t := l.create_tween()
	t.tween_interval(seconds)
	t.tween_property(l, "modulate:a", 0.0, 0.5)
	t.tween_callback(l.queue_free)


func map_ping(where: Vector2) -> void:
	radar.ping = where
	radar.ping_age = 0.0


func _cover(content: Control) -> void:
	if curtain:
		curtain.queue_free()
	var c := ColorRect.new()
	c.color = Color(0.05, 0.03, 0.03, 0.72)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(mid)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(Look.PANEL, Look.EDGE, 2, 8, 30))
	p.add_child(content)
	mid.add_child(p)
	root.add_child(c)
	curtain = c
	get_tree().paused = true


func _uncover() -> void:
	curtain.queue_free()
	curtain = null
	get_tree().paused = false


func show_pause() -> void:
	if curtain:
		return
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(Look.label("Paused", 44, Look.CREAM, true))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 40)
	v.add_child(h)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.add_child(Look.button("Back to the battle", _uncover, 26, 300))
	left.add_child(Look.button("Start again", func(): game.restart.emit(), 26))
	left.add_child(Look.button("Main menu", func(): game.quit_to_menu.emit(), 26))
	left.add_child(Look.button("Quit game", func(): get_tree().quit(), 26))
	left.add_child(Look.sound_settings(game.sound))
	h.add_child(left)
	h.add_child(Look.controls_help())
	_cover(v)


func show_end(won: bool) -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.add_child(Look.label("Victory" if won else "Defeat", 72, Look.GOLD if won else Look.BAD, true))
	v.add_child(Look.label(("%s holds the desert." if won else "%s has lost its last building.") % Catalog.HOUSES[game.me.house].name, 26))
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 40)
	for r in [["Time", clock.text.get_slice("   ", 0)], ["Enemies destroyed", str(game.me.stats.killed)], ["Losses", str(game.me.stats.lost)], ["Spice income", "%d credits" % game.me.stats.mined]]:
		g.add_child(Look.label(r[0], 24, Look.DIM))
		g.add_child(Look.label(r[1], 24))
	v.add_child(g)
	v.add_child(Look.button("Play again", func(): game.restart.emit(), 26, 340))
	v.add_child(Look.button("Main menu", func(): game.quit_to_menu.emit(), 26))
	_cover(v)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and curtain and not game.world.over:
		_uncover()
		get_viewport().set_input_as_handled()


## Makes the description smaller until it fits the room above the bottom buttons.
func _fit_text() -> void:
	var font := info_text.get_theme_font("font")
	var room := about_room.size.y - info_title.get_combined_minimum_size().y
	var points := 19
	while points > 13 and font.get_multiline_string_size(info_text.text, HORIZONTAL_ALIGNMENT_LEFT, about_room.size.x, points).y > room:
		points -= 1
	info_text.add_theme_font_size_override("font_size", points)
	fitted = info_text.text
