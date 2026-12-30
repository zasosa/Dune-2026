class_name Menu
extends Control
## Title screen: a slow view over the map, then the choice of house and difficulty.

signal chosen(house: String, opponents: int, level: String, map_name: String, worms: bool)

const MAP := "twin_plateaus"               ## shown behind the menu, and the first choice
const MAPS := ["twin_plateaus", "crimson_rift", "governors_valley", "six_citadels", "long_erg", "burial_ring", "throne_basin"]
var sound: Sound
var stage := Node2D.new()
var camera := Camera2D.new()
var layer := CanvasLayer.new()
var page := Control.new()
var level := "normal"
var map_name := MAP
var opponents := 1
var time := 0.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	theme = Look.theme()
	_scene()
	add_child(layer)
	var shade := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(0.06, 0.035, 0.03, 0.94))
	g.gradient.set_color(1, Color(0.06, 0.035, 0.03, 0.05))
	g.fill_to = Vector2(0.85, 0)
	shade.texture = g
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	page.theme = Look.theme()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(page)
	_front()


func _scene() -> void:
	add_child(stage)
	var ground := Ground.new()
	var map := Game.load_map(MAP)
	ground.setup(map)
	stage.add_child(ground)
	var things := Node2D.new()
	things.y_sort_enabled = true
	stage.add_child(things)
	var w := World.new()
	var side := Side.new()
	side.house = "t"
	w.map = map
	w.size = int(map.size)
	w.terrain = PackedStringArray(map.terrain)
	for k: String in Catalog.UNITS:
		w.navs[k] = Nav.new()
		w.navs[k].setup(k, w.size, w.terrain)
	for p in [["yard", 11, 38], ["refinery", 16, 35], ["works", 17, 42], ["power", 11, 32], ["barracks", 13, 44], ["power", 21, 38]]:
		if w.why_not(p[0], side, Vector2i(p[1], p[2]), false) == "":
			var b := w.add_building(p[0], side, Vector2i(p[1], p[2]))
			b.age = 9.0
			var v := BuildingView.new()
			v.setup(b)
			things.add_child(v)
	camera.position = Iso.to_screen(Vector2(14, 39))
	stage.add_child(camera)
	camera.make_current()
	ground.show_area(Rect2(camera.position - Vector2(1500, 900), Vector2(3000, 1800)), true)


func _process(dt: float) -> void:
	time += dt
	camera.position = Iso.to_screen(Vector2(14, 39)) + Vector2(-330 + sin(time * 0.05) * 130.0, cos(time * 0.04) * 40.0)
	camera.zoom = Vector2.ONE * 1.12


func _clear() -> VBoxContainer:
	for c in page.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	v.offset_left = 96
	v.offset_top = 70
	v.offset_bottom = -60
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	page.add_child(v)
	return v


func _press(next: Callable) -> Callable:
	return func():
		sound.play("menuclick")
		next.call()


func _front() -> void:
	var v := _clear()
	v.add_child(Look.label("SUNRIFT", 120, Look.CREAM, true))
	v.add_child(Look.label("Four houses, one desert, and worms under the sand", 28, Look.GOLD))
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	v.add_child(gap)
	for b in [["New battle", _maps if MAPS.size() > 1 else _houses], ["Controls", _controls], ["Settings", _settings], ["Quit", func(): get_tree().quit()]]:
		var q := Look.button(b[0], _press(b[1]), 30, 340)
		q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		q.alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(q)


func _back(v: VBoxContainer) -> void:
	var b := Look.button("Back", _press(_front), 26, 200)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)


func _controls() -> void:
	var v := _clear()
	v.add_child(Look.label("Controls", 60, Look.CREAM, true))
	v.add_child(Look.controls_help())
	_back(v)


func _settings() -> void:
	var v := _clear()
	v.add_child(Look.label("Settings", 60, Look.CREAM, true))
	var s := Look.sound_settings(sound)
	s.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(s)
	_back(v)


func _houses() -> void:
	var v := _clear()
	v.add_child(Look.label("Choose your house", 60, Look.CREAM, true))
	var titles := {}
	for k: String in Opponent.LEVELS:
		titles[k] = Opponent.LEVELS[k].title
	_choice(v, "Difficulty", titles, level, func(k): level = k)
	var most := mini(Game.load_map(map_name).start.size(), Catalog.HOUSES.size()) - 1
	opponents = mini(opponents, most)
	if most > 1:
		var numbers := {}
		for n in range(1, most + 1):
			numbers[n] = str(n)
		_choice(v, "Opponents", numbers, opponents, func(n): opponents = n)
	_choice(v, "Sandworms", {true: "On", false: "Off"}, sound.worms, func(k): sound.worms = k; sound.apply())
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 16)
	v.add_child(cards)
	for h: String in Catalog.HOUSES:
		cards.add_child(_house_card(h))
	_back(v)


## A row of buttons of which one is marked.
func _choice(v: VBoxContainer, title: String, options: Dictionary, now: Variant, pick: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var head := Look.label(title, 24, Look.DIM)
	head.custom_minimum_size.x = 120
	row.add_child(head)
	v.add_child(row)
	var buttons := {}
	var mark := func(chosen_one: Variant):
		for k: Variant in buttons:
			var on: bool = k == chosen_one
			buttons[k].add_theme_stylebox_override("normal", Look.box(Color("5d3a28") if on else Look.RAISED, Look.GOLD if on else Look.EDGE, 1, 4, 9))
	for k: Variant in options:
		var b := Look.button(options[k], func(): pick.call(k); sound.play("menuclick"); mark.call(k), 24, 90)
		buttons[k] = b
		row.add_child(b)
	mark.call(now)


func _maps() -> void:
	var v := _clear()
	v.add_child(Look.label("Choose a map", 60, Look.CREAM, true))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	v.add_child(grid)
	for id: String in MAPS:
		var m := Game.load_map(id)
		var b := Look.button("", _press(func(): map_name = id; _houses()), 24)
		b.custom_minimum_size = Vector2(330, 236)
		grid.add_child(b)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 12; box.offset_right = -12; box.offset_top = 10; box.offset_bottom = -8
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(box)
		var pic := TextureRect.new()
		pic.texture = load("res://art/ground/%s/minimap.png" % id)
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(300, 150)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pic)
		box.add_child(Look.label(m.title, 28, Look.CREAM, true))
		box.add_child(Look.label("Up to %d houses, %d x %d tiles" % [mini(m.start.size(), Catalog.HOUSES.size()), m.size, m.size], 20, Look.DIM))
	_back(v)


func _house_card(h: String) -> Control:
	var d: Dictionary = Catalog.HOUSES[h]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(330, 400)
	b.add_theme_stylebox_override("normal", Look.box(Color(Look.PANEL, 0.96), d.color.darkened(0.35), 2, 6, 14))
	b.add_theme_stylebox_override("hover", Look.box(Look.RAISED, d.color, 3, 6, 14))
	b.pressed.connect(func(): sound.play("menuclick"); chosen.emit(h, opponents, level, map_name, sound.worms))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14; v.offset_right = -14; v.offset_top = 14; v.offset_bottom = -14
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic := TextureRect.new()
	pic.texture = Art.icon(h, "yard")
	pic.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.custom_minimum_size = Vector2(300, 190)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	v.add_child(Look.label(d.name, 40, d.color, true))
	v.add_child(Look.label(d.motto, 22, Look.GOLD))
	var t := Look.label(d.text, 21)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	return b
