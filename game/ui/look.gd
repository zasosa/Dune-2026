class_name Look
## Colours and shared widgets.

const INK := Color("150d0b")
const PANEL := Color("231713")
const RAISED := Color("33221b")
const EDGE := Color("6b4630")
const CREAM := Color("f3e3c8")
const DIM := Color("a98f77")
const GOLD := Color("ffb347")
const BAD := Color("ff7a5c")

static var _theme: Theme


static func box(fill: Color, edge := EDGE, width := 1, radius := 4, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	return s


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = load("res://fonts/BarlowCondensed-SemiBold.ttf")
	t.default_font_size = 22
	t.set_color("font_color", "Label", CREAM)
	t.set_stylebox("normal", "Button", box(RAISED, EDGE, 1, 4, 9))
	t.set_stylebox("hover", "Button", box(Color("4a3024"), GOLD, 1, 4, 9))
	t.set_stylebox("pressed", "Button", box(Color("5d3a28"), GOLD, 2, 4, 9))
	t.set_stylebox("disabled", "Button", box(Color("1d1411"), Color("3d2a20"), 1, 4, 9))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", CREAM)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", GOLD)
	t.set_color("font_disabled_color", "Button", Color("6d5a4b"))
	t.set_stylebox("panel", "PanelContainer", box(PANEL, EDGE, 1, 6, 14))
	_theme = t
	return t


static func label(text: String, size := 22, color := CREAM, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", load("res://fonts/BarlowCondensed-Bold.ttf"))
	return l


static func button(text: String, action: Callable, size := 24, width := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size.x = width
	b.pressed.connect(action)
	return b


static func slider(text: String, value: float, change: Callable) -> Control:
	var row := HBoxContainer.new()
	var l := label(text, 22)
	l.custom_minimum_size.x = 110
	row.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = value
	s.custom_minimum_size = Vector2(220, 30)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.value_changed.connect(change)
	row.add_child(s)
	return row


static func sound_settings(sound: Sound) -> Control:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.add_child(slider("Music", sound.music_level, func(x): sound.music_level = x; sound.apply()))
	v.add_child(slider("Sounds", sound.sound_level, func(x): sound.sound_level = x; sound.apply(); sound.play("menuclick")))
	v.add_child(slider("Voices", sound.voice_level, func(x): sound.voice_level = x; sound.apply(); sound.reply("i", "soldier", "select")))
	var files := HBoxContainer.new()
	files.add_theme_constant_override("separation", 8)
	files.add_child(button("Next track", sound.next, 22))
	files.add_child(button("My music", func(): OS.shell_open(ProjectSettings.globalize_path(Sound.MUSIC)), 22))
	files.add_child(button("My sounds", func(): OS.shell_open(ProjectSettings.globalize_path(Sound.SOUNDS)), 22))
	v.add_child(files)
	v.add_child(button("Full screen on or off", func():
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN), 22))
	var air := button("", func(): pass, 22)
	var tell := func(): air.text = "Wind and blowing sand: %s" % ("on" if Wind.on else "off")
	air.pressed.connect(func(): Wind.on = not Wind.on; sound.apply(); tell.call())
	tell.call()
	v.add_child(air)
	return v


static func controls_help() -> Control:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 26)
	g.add_theme_constant_override("v_separation", 5)
	for row in [["Left click or drag", "Select"], ["Right click", "Move, attack or harvest (Ctrl + click works too)"], ["A, then click", "Drive there and fight on the way"], ["S", "Stop"], ["F", "Select the whole army"], ["D, or click it again", "Plant a Fremen thumper"], ["Q", "Use the power of your hero"], ["Right click your Airfield", "Send aircraft home to reload"], ["Ctrl or Cmd + 1 to 9", "Save a group, press the number to call it"], ["Double click", "Select all units of that kind on screen"], ["Arrow keys, screen edge, two fingers", "Move the view"], ["Mouse wheel or pinch", "Zoom"], ["H", "Back to your base"], ["Right click in the build menu", "Cancel and get the money back"], ["Esc", "Menu"]]:
		g.add_child(label(row[0], 21, GOLD))
		g.add_child(label(row[1], 21))
	return g
