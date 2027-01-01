class_name Menu
extends Control
## Title screen: a slow view over the map, then the choice of house and difficulty.

signal chosen(house: String, opponents: int, level: String, map_name: String, worms: bool, fog: bool)

const FIRST := "twin_plateaus"
const MAP := "six_citadels"                ## shown behind the menu
const MAPS := ["twin_plateaus", "crimson_rift", "governors_valley", "six_citadels", "long_erg", "burial_ring", "throne_basin", "river_of_dust", "eight_winds", "long_road", "twin_landings"]
var sound: Sound
var stage: Game
var home := Vector2.ZERO
var layer := CanvasLayer.new()
var page := Control.new()
var level := "normal"
var map_name := FIRST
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
	g.width = 1024
	g.height = 4
	g.fill_to = Vector2(0.72, 0)
	shade.texture = g
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(shade)
	page.theme = Look.theme()
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(page)
	_front()


## A battle plays by itself behind the menu.
func _scene() -> void:
	var houses := Catalog.HOUSES.keys()
	houses.shuffle()
	stage = Game.new()
	stage.demo = true
	stage.sound = Hush.new()
	stage.add_child(stage.sound)
	stage.configure(houses[0], houses.slice(1, 4), "normal", MAP, false)
	add_child(stage)
	home = stage.camera.position


func _process(dt: float) -> void:
	time += dt
	stage.camera.goal_zoom = 0.95
	stage.camera.position = home + Vector2(-430 + sin(time * 0.05) * 170.0, -190 + cos(time * 0.037) * 90.0)
	if time > 420.0:                          # a fresh battle before one side is wiped out
		time = 0.0
		stage.queue_free()
		_scene()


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
	var name_ := Look.label("SUNRIFT", 132, Look.CREAM, true)
	var wide := FontVariation.new()
	wide.base_font = load("res://fonts/BarlowCondensed-Bold.ttf")
	wide.spacing_glyph = 10
	name_.add_theme_font_override("font", wide)
	name_.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.01, 0.8))
	name_.add_theme_constant_override("shadow_offset_x", 0)
	name_.add_theme_constant_override("shadow_offset_y", 5)
	name_.add_theme_constant_override("shadow_outline_size", 14)
	v.add_child(name_)
	var line := ColorRect.new()                # a thin sunlit line under the name
	line.color = Look.GOLD
	line.custom_minimum_size = Vector2(458, 3)
	line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(line)
	var sub := Look.label("Four houses, one desert, and worms under the sand", 28, Look.GOLD)
	sub.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.01, 0.75))
	sub.add_theme_constant_override("shadow_outline_size", 10)
	v.add_child(sub)
	var gap := Control.new()
	gap.custom_minimum_size.y = 24
	v.add_child(gap)
	for b in [["New battle", _maps if MAPS.size() > 1 else _houses], ["Controls", _controls], ["Settings", _settings], ["Quit", func(): get_tree().quit()]]:
		var q := Look.button(b[0], _press(b[1]), 30, 340)
		q.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		q.alignment = HORIZONTAL_ALIGNMENT_LEFT
		for state in ["normal", "hover", "pressed"]:
			var b2: StyleBoxFlat = Look.theme().get_stylebox(state, "Button").duplicate()
			b2.content_margin_left = 20
			b2.border_width_left = 4
			q.add_theme_stylebox_override(state, b2)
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
	_choice(v, "Fog of war", {true: "On", false: "Off"}, sound.fog, func(k): sound.fog = k; sound.apply())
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
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for id: String in MAPS:
		var m := Game.load_map(id)
		var b := Look.button("", _press(func(): map_name = id; _houses()), 24)
		b.custom_minimum_size = Vector2(330, 198)
		grid.add_child(b)
		var box := VBoxContainer.new()
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.offset_left = 12; box.offset_right = -12; box.offset_top = 8; box.offset_bottom = -6
		box.add_theme_constant_override("separation", 0)
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(box)
		var pic := Control.new()
		var t: Texture2D = load("res://art/ground/%s/minimap.png" % id)
		pic.draw.connect(func(): RadarMap.diamond(pic, t, Rect2(Vector2.ZERO, pic.size)))
		pic.custom_minimum_size = Vector2(260, 130)
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pic)
		box.add_child(Look.label(m.title, 26, Look.CREAM, true))
		box.add_child(Look.label("%s, up to %d houses, %d x %d tiles" % ["Small" if m.size < 70 else "Medium" if m.size < 110 else "Large" if m.size < 150 else "Huge", mini(m.start.size(), Catalog.HOUSES.size()), m.size, m.size], 18, Look.DIM))
	_back(v)


func _house_card(h: String) -> Control:
	var d: Dictionary = Catalog.HOUSES[h]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(330, 400)
	b.add_theme_stylebox_override("normal", PaintedFrame.of(h, "card", Vector2(14, 14), 0.8))
	b.add_theme_stylebox_override("hover", PaintedFrame.of(h, "card_hover", Vector2(14, 14), 0.8))
	b.add_theme_stylebox_override("pressed", PaintedFrame.of(h, "card_ready", Vector2(14, 14), 0.8))
	b.pressed.connect(func(): sound.play("menuclick"); chosen.emit(h, opponents, level, map_name, sound.worms, sound.fog))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 24; v.offset_right = -22; v.offset_top = 20; v.offset_bottom = -18
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var pic := TextureRect.new()
	pic.texture = Art.icon(h, "yard")
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(270, 180)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	v.add_child(Look.label(d.name, 40, d.color, true))
	v.add_child(Look.label(d.motto, 22, Look.GOLD))
	var t := Look.label(d.text, 21)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	return b
