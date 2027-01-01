class_name BuildingView
extends Node2D
## A building with its moving parts, lamps and smoke. When power is short, what needs it slows down and stops.

const RISE := 1.65                     ## seconds in which a new building unfolds
var building: Building
var harm := Damage.new()               ## smoke and flames on it
var game: Game
var art: Dictionary
var texture: Texture2D
var name_ := ""                        ## of its pictures; a yard changes them with its level
var turn: Array[float] = []            ## frame of each moving part, with fractions
var speed: Array[float] = []           ## its speed, 0 to 1 and more in a strong wind
var glow := 0.0
var _lamps: Node2D
var _phase := randf() * TAU
var _smoke: Node2D
var _sheet: Texture2D                  ## pictures of the unfolding
var _puff := 0.0                       ## how thick the smoke is


func setup(b: Building, g: Game = null) -> void:
	building = b
	game = g
	name_ = Art.of(b)
	art = Art.all().buildings[name_]
	texture = Art.texture("buildings/" + name_)
	for p: Dictionary in art.get("anim", []):
		turn.append(randf() * p.frames)
		speed.append(0.0)
	if art.get("glow", false) or art.get("anim", []).any(func(p): return p.add):
		_lamps = Node2D.new()
		_lamps.material = CanvasItemMaterial.new()
		_lamps.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_lamps.draw.connect(_draw_lamps)
		add_child(_lamps)
	if game and art.has("smoke"):
		_smoke = Node2D.new()
		_smoke.modulate.a = 0.0
		_smoke.draw.connect(_draw_smoke)
		add_child(_smoke)
	# sorted by the lowest corner of the footprint
	position = Iso.to_screen(b.middle())
	if b.age < RISE:
		ResourceLoader.load_threaded_request(_sheet_path())


func corner() -> Vector2:
	return Iso.to_screen(Vector2(building.cell)) - position + Vector2(art.origin[0], art.origin[1])


func working() -> bool:
	var b := building
	if b.kind == "refinery":
		return b.visitor != null and b.visitor.cell == b.door
	if not b.side.lines.has(b.kind):
		return false
	var line: Array = b.side.lines[b.kind]
	return not line.is_empty() and not line[0].ready and not line[0].waiting


func _pace(when: String) -> float:
	match when:
		"wind": return 0.3 + 1.5 * (game.wind.strength if game and Wind.on else 0.25)
		"powered": return 0.0 if building.side.low_power() else 1.0
		"working": return 1.0 if working() else 0.0
	return 1.0


func _process(dt: float) -> void:
	if building.age < RISE + 0.4:
		queue_redraw()
	var parts: Array = art.get("anim", [])
	for i in parts.size():
		var p: Dictionary = parts[i]
		speed[i] = lerpf(speed[i], _pace(p.when), 1.0 - exp(-dt / 0.8))
		var before := _frame(p, turn[i])
		turn[i] = fposmod(turn[i] + p.fps * speed[i] * dt, p.frames * 2.0 if p.loop == "pingpong" else float(p.frames))
		if _frame(p, turn[i]) != before:
			queue_redraw()
			if p.add:
				_lamps.queue_redraw()
	if _lamps:
		glow = lerpf(glow, 0.12 if building.side.low_power() else 1.0, 1.0 - exp(-dt / 0.5))
		var t := Time.get_ticks_msec() / 1000.0
		var beat := 0.70 + 0.28 * sin(t * 1.5 + _phase)
		if building.side.house in ["k", "t"]:  # fire flickers
			beat = 0.72 + 0.12 * sin(t * 6.1 + _phase) + 0.09 * sin(t * 10.7 + _phase * 2.0) + 0.07 * sin(t * 2.3 + _phase * 3.0)
		_lamps.modulate = Color(1, 1, 1, clampf(glow * beat, 0.0, 1.0) * smoothstep(RISE, RISE + 0.8, building.age))
	if _smoke:
		var thick := 0.0 if building.age < RISE or building.side.low_power() else (1.0 if working() else 0.6)
		_puff = lerpf(_puff, thick, 1.0 - exp(-dt / 1.5))
		_smoke.modulate.a = _puff
		_smoke.queue_redraw()


## Every chimney runs the common loop from another picture.
func _draw_smoke() -> void:
	var a: Dictionary = Art.all().smoke
	var size := Vector2(a.size[0], a.size[1])
	for i: int in art.smoke.size():
		var n := int((Time.get_ticks_msec() / 1000.0 + _phase * 3.0 + i * 1.1) * a.fps) % int(a.frames)
		var mouth: Vector2 = corner() + Vector2(art.smoke[i][0], art.smoke[i][1]) * art.scale
		@warning_ignore("integer_division")
		var from := Vector2(n % int(a.cols), n / int(a.cols)) * size
		_smoke.draw_texture_rect_region(Art.texture("anim/smoke"), Rect2(mouth - Vector2(a.anchor[0], a.anchor[1]) * art.scale, size * art.scale), Rect2(from, size))


static func _frame(p: Dictionary, at: float) -> int:
	if p.loop != "pingpong":
		return int(at) % int(p.frames)
	return mini(int(at if at < p.frames else p.frames * 2.0 - at), int(p.frames) - 1)      # the pictures slow down at the ends


static func _part(on: CanvasItem, p: Dictionary, n: int, at: Vector2, zoom: float, tint := Color.WHITE) -> void:
	var size := Vector2(p.size[0], p.size[1])
	var from := Vector2(n % int(p.cols), n / int(p.cols)) * size
	on.draw_texture_rect_region(Art.texture("anim/" + p.sheet), Rect2(at + Vector2(p.at[0], p.at[1]) * zoom, size * zoom), Rect2(from, size), tint)


func _draw() -> void:
	if building.age < RISE:
		_unfold()
		return
	_sheet = null
	var parts: Array = art.get("anim", [])
	var seen := Color(1, 1, 1, smoothstep(RISE, RISE + 0.25, building.age))
	for i in parts.size():
		if parts[i].under:
			_part(self, parts[i], _frame(parts[i], turn[i]), corner(), art.scale, seen)
	draw_texture_rect(texture, Rect2(corner(), texture.get_size() * art.scale), false)
	for i in parts.size():
		if not parts[i].under and not parts[i].add:
			_part(self, parts[i], _frame(parts[i], turn[i]), corner(), art.scale, seen)


## A packed container opens, walls swing up and lock, roofs and masts slide out of each other. The sheet is large,
## so it is loaded in the background when the building is placed and forgotten when it stands.
func _unfold() -> void:
	if _sheet == null:
		if ResourceLoader.load_threaded_get_status(_sheet_path()) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and building.age < 0.3:
			return
		_sheet = ResourceLoader.load_threaded_get(_sheet_path())
	var u: Dictionary = art.unfold
	var n := mini(int(building.age * u.fps), int(u.frames) - 1)
	var size := Vector2(u.size[0], u.size[1])
	@warning_ignore("integer_division")
	var from := Vector2(n % int(u.cols), n / int(u.cols)) * size
	draw_texture_rect_region(_sheet, Rect2(corner() + Vector2(u.at[0], u.at[1]) * art.scale, size * 2.0 * art.scale), Rect2(from, size))


func _sheet_path() -> String:
	return "res://art/unfold/%s.png" % name_


func _draw_lamps() -> void:
	if art.get("glow", false):
		var t := Art.texture("anim/%s_glow" % name_)
		_lamps.draw_texture_rect(t, Rect2(corner(), t.get_size() * art.scale), false)
	var parts: Array = art.get("anim", [])
	for i in parts.size():
		if parts[i].add:
			_part(_lamps, parts[i], _frame(parts[i], turn[i]), corner(), art.scale)


static func ghost(on: CanvasItem, house: String, kind: String, cell: Vector2i, tint: Color) -> void:
	var a := Art.building(house, kind)
	var t := Art.texture("buildings/" + Art.key(house, kind))
	var at := Iso.to_screen(Vector2(cell)) + Vector2(a.origin[0], a.origin[1])
	for p: Dictionary in a.get("anim", []):
		if p.under:
			_part(on, p, 0, at, a.scale, tint)
	on.draw_texture_rect(t, Rect2(at, t.get_size() * a.scale), false, tint)
	for p: Dictionary in a.get("anim", []):
		if not p.under and not p.add:
			_part(on, p, 0, at, a.scale, tint)
