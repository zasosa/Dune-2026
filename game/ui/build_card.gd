class_name BuildCard
extends Control
## One entry of the build menu: picture, full name, price and progress.

signal picked(kind: String)
signal dropped(kind: String)
signal hovered(kind: String)

var kind := ""
var side: Side
var world: World
var over := false


func setup(k: String, s: Side, w: World) -> void:
	kind = k
	side = s
	world = w
	custom_minimum_size = Vector2(150, 128)
	mouse_entered.connect(func(): over = true; hovered.emit(kind))
	mouse_exited.connect(func(): over = false; hovered.emit(""))


func _process(_dt: float) -> void:
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and not e.ctrl_pressed:
			picked.emit(kind)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_LEFT:
			dropped.emit(kind)
			accept_event()


## What the card says under the name.
func status() -> String:
	var need := world.missing(side, kind)
	if not need.is_empty():
		return "Needs " + Catalog.title(need[0])
	var line: Array = side.lines[side.line_of(kind)]
	var mine := side.count(kind)
	if mine > 0:
		var first: bool = line[0].kind == kind
		if first and line[0].ready:
			return "Click to place" if Catalog.BUILDINGS.has(kind) else "Waiting for room"
		if first and line[0].waiting:
			return "Needs credits"
		return "%d%%" % int(line[0].progress * 100.0) if first else "Waiting"
	return "%d credits" % Catalog.info(kind).cost


func _draw() -> void:
	var def := Catalog.info(kind)
	var line: Array = side.lines[side.line_of(kind)]
	var open := world.missing(side, kind).is_empty()
	var mine := side.count(kind)
	var active: bool = mine > 0 and line[0].kind == kind
	var ready: bool = active and line[0].ready
	var busy := Catalog.BUILDINGS.has(kind) and not line.is_empty() and not active
	var edge := Look.GOLD if ready or (over and open) else Look.EDGE
	draw_style_box(Look.box(Look.RAISED if open else Look.INK, edge, 2 if ready else 1, 4, 0), Rect2(Vector2.ZERO, size))
	var pic := Rect2(4, 4, size.x - 8, size.y - 54)
	var t := Art.icon(side.house, kind)
	var want := pic.size.x / pic.size.y
	var src := Rect2(0, 0, t.get_width(), t.get_width() / want)
	src.position.y = (t.get_height() - src.size.y) / 2.0
	if src.size.y > t.get_height():
		src = Rect2(0, 0, t.get_height() * want, t.get_height())
		src.position.x = (t.get_width() - src.size.x) / 2.0
	draw_texture_rect_region(t, pic, src, Color.WHITE if open and not busy else Color(0.36, 0.33, 0.32))
	if active and not ready:
		var p: float = line[0].progress
		draw_rect(Rect2(pic.position, Vector2(pic.size.x, pic.size.y * (1.0 - p))), Color(0.05, 0.03, 0.03, 0.66))
		draw_rect(Rect2(pic.position + Vector2(0, pic.size.y - 5), Vector2(pic.size.x * p, 5)), Look.GOLD)
	if ready and int(Time.get_ticks_msec() / 400.0) % 2 == 0:
		draw_rect(pic, Color(1, 0.75, 0.3, 0.18))
	var font := Look.theme().default_font
	if mine > 1 or (mine > 0 and Catalog.UNITS.has(kind)):
		draw_rect(Rect2(size.x - 34, 6, 28, 26), Color(0.08, 0.05, 0.04, 0.9))
		draw_string(font, Vector2(size.x - 34, 27), str(mine), HORIZONTAL_ALIGNMENT_CENTER, 28, 22, Look.GOLD)
	draw_string(font, Vector2(2, size.y - 29), def.name, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, 20, Look.CREAM if open else Look.DIM)
	var poor: bool = open and mine == 0 and side.credits < def.cost
	var line_size := 17
	while line_size > 12 and font.get_string_size(status(), HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x > size.x - 6:
		line_size -= 1
	draw_string(font, Vector2(2, size.y - 9), status(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, line_size, Look.GOLD if ready or active else (Look.BAD if poor else Look.DIM))
