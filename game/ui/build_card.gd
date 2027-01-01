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
var small := false                     ## concrete cards are narrow and show a short name


func setup(k: String, s: Side, w: World) -> void:
	kind = k
	side = s
	world = w
	small = Catalog.SLABS.has(k)
	custom_minimum_size = Vector2(72, 80) if small else Vector2(98, 116 if Catalog.paves(s.house) else 128) if Catalog.by_yard(k) else Vector2(150, 104)
	mouse_entered.connect(func(): over = true; hovered.emit(kind))
	mouse_exited.connect(func(): over = false; hovered.emit(""))


func _process(_dt: float) -> void:
	if kind == "level2" and side.level >= 2:       # the same card goes on to the next level
		kind = "level3"
		if over:
			hovered.emit(kind)
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT and not e.ctrl_pressed:
			picked.emit(kind)
			accept_event()
		elif e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_LEFT:
			dropped.emit(kind)
			accept_event()


func _done() -> bool:
	return Catalog.LEVELS.has(kind) and side.level >= Catalog.LEVELS[kind].level


## What the card says under the name.
func status() -> String:
	if _done():
		return "Highest level"
	var need := world.missing(side, kind)
	if not need.is_empty():
		return "Needs " + Catalog.info(need[0]).get("short", Catalog.title(need[0]))
	var line: Array = side.lines[side.line_of(kind)]
	var mine := side.count(kind)
	var gone := "" if Catalog.by_yard(kind) else world.heroes.why_not_train(side, kind)
	if gone != "":
		return gone
	if mine > 0:
		var first: bool = line[0].kind == kind
		if first and line[0].ready:
			return ("Place" if small else "Click to place" if size.x > 120 else "Place it") if Catalog.by_yard(kind) else "Waiting for room"
		if first and line[0].waiting:
			return "Needs credits"
		return "%d%%" % int(line[0].progress * 100.0) if first else "Waiting"
	return ("%d cr." if small else "%d credits") % Catalog.info(kind, side.house).cost


func _draw() -> void:
	var def := Catalog.info(kind, side.house)
	var line: Array = side.lines[side.line_of(kind)]
	var open := world.missing(side, kind).is_empty() and not _done() and (Catalog.by_yard(kind) or world.heroes.why_not_train(side, kind) == "")
	var mine := side.count(kind)
	var active: bool = mine > 0 and line[0].kind == kind
	var ready: bool = active and line[0].ready
	var busy := Catalog.by_yard(kind) and not line.is_empty() and not active
	var bright := ready and int(Time.get_ticks_msec() / 400.0) % 2 == 0
	draw_style_box(PaintedFrame.of(side.house, "card_ready" if bright else "card_off" if not open else "card_hover" if over or ready else "card"), Rect2(Vector2.ZERO, size))
	var pic := Rect2(8, 8, size.x - 16, size.y - (52 if small else 57))
	var t := Art.icon(side.house, kind)
	var k := minf(pic.size.x / t.get_width(), pic.size.y / t.get_height())
	var fit := t.get_size() * k
	draw_texture_rect(t, Rect2(pic.get_center() - fit / 2.0, fit), false, Color.WHITE if open and not busy else Color(0.72, 0.67, 0.64) if open else Color(0.56, 0.52, 0.50))
	if active and not ready:
		var p: float = line[0].progress
		var top := fit.y * (1.0 - p)
		draw_texture_rect_region(t, Rect2(pic.get_center() - fit / 2.0, Vector2(fit.x, top)), Rect2(0, 0, t.get_width(), t.get_height() * (1.0 - p)), Color(0.12, 0.10, 0.10, 0.72))
		draw_rect(Rect2(pic.position + Vector2(0, pic.size.y - 4), Vector2(pic.size.x * p, 4)), PaintedFrame.colors(side.house).glow)
	var font := Look.theme().default_font
	if mine > 1 or (mine > 0 and not Catalog.by_yard(kind)):
		draw_rect(Rect2(size.x - 34, 6, 28, 26), Color(0.08, 0.05, 0.04, 0.9))
		draw_string(font, Vector2(size.x - 34, 27), str(mine), HORIZONTAL_ALIGNMENT_CENTER, 28, 22, Look.GOLD)
	var title: String = def.get("short", def.name) if small else def.name
	var points := 18 if small else 20
	while points > 13 and font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > size.x - 14:
		points -= 1
	draw_string(font, Vector2(2, size.y - (27 if small else 31)), title, HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, points, Look.CREAM if open else Look.DIM)
	var poor: bool = open and mine == 0 and side.credits < def.cost
	var line_size := 17
	while line_size > 11 and font.get_string_size(status(), HORIZONTAL_ALIGNMENT_LEFT, -1, line_size).x > size.x - 18:
		line_size -= 1
	draw_string(font, Vector2(2, size.y - (11 if small else 12)), status(), HORIZONTAL_ALIGNMENT_CENTER, size.x - 4, line_size, Color.WHITE if ready or active else (Look.BAD if poor else Color("c9b195") if open else Look.DIM))
