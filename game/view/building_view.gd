class_name BuildingView
extends Node2D
## A building with its moving parts, lamps and smoke. When power is short, what needs it slows down and stops.

const RISE := 1.7                      ## seconds in which a new building unfolds
const FLOORS := 5
const PANELS := 6
var building: Building
var game: Game
var art: Dictionary
var texture: Texture2D
var turn: Array[float] = []            ## frame of each moving part, with fractions
var speed: Array[float] = []           ## its speed, 0 to 1 and more in a strong wind
var glow := 0.0
var _lamps: Node2D
var _phase := randf() * TAU
var _smoke: Node2D
var _puff := 0.0                       ## how thick the smoke is


func setup(b: Building, g: Game = null) -> void:
	building = b
	game = g
	art = Art.building(b.side.house, b.kind)
	texture = Art.texture("buildings/%s_%s" % [b.side.house, b.kind])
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
	var parts: Array = art.get("anim", [])
	var seen := Color(1, 1, 1, smoothstep(RISE, RISE + 0.25, building.age))
	for i in parts.size():
		if parts[i].under:
			_part(self, parts[i], _frame(parts[i], turn[i]), corner(), art.scale, seen)
	draw_texture_rect(texture, Rect2(corner(), texture.get_size() * art.scale), false)
	for i in parts.size():
		if not parts[i].under and not parts[i].add:
			_part(self, parts[i], _frame(parts[i], turn[i]), corner(), art.scale, seen)


## Unpacks like a folded kit: a base plate slides open, then floor after floor comes up out of the one below
## while its wall panels swing outwards from the front corner and lock. Floors are cut along the isometric edges.
func _unfold() -> void:
	if art.has("unfold"):                             # drawn pictures, at half size
		var u: Dictionary = art.unfold
		var n := mini(int(building.age / RISE * u.frames), int(u.frames) - 1)
		var size := Vector2(u.size[0], u.size[1])
		@warning_ignore("integer_division")
		var from := Vector2(n % int(u.cols), n / int(u.cols)) * size
		draw_texture_rect_region(Art.texture("anim/%s_%s_unfold" % [building.side.house, building.kind]), Rect2(corner() + Vector2(u.at[0], u.at[1]) * art.scale, size * 2.0 * art.scale), Rect2(from, size))
		return
	var full := _solid()                              # the part of the picture that is not empty
	var t: float = building.age
	var foot := Vector2(building.def.foot)
	var plate := ease(clampf(t / 0.35, 0.0, 1.0), 0.35)
	var here := Vector2(building.cell) + foot / 2.0
	var d := PackedVector2Array()
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		d.append(Iso.to_screen(here + c * foot * 0.44 * plate) - position)
	var gone := 1.0 - smoothstep(RISE * 0.45, RISE * 0.9, t)
	draw_colored_polygon(d, Color(0.27, 0.21, 0.18, 0.85 * gone))
	d.append(d[0])
	draw_polyline(d, Color(0.12, 0.08, 0.07, 0.8 * gone), 3.0, true)
	var step := (RISE - 0.2 - 0.5) / (FLOORS - 1)
	var middle := full.get_center().x
	var wide := full.size.x / PANELS
	var low := full.end.y + full.size.x * 0.25         # the front corner; the cuts climb from there to both sides
	var high := (low - full.position.y) / FLOORS
	for k in range(FLOORS - 1, -1, -1):               # upper floors first: they come from behind the lower ones
		var e := clampf((t - 0.2 - step * k) / 0.5, 0.0, 1.0)
		if e <= 0.0:
			continue
		var sink := high * pow(1.0 - minf(e / 0.6, 1.0), 3.0) if k > 0 else 0.0
		var hinge := [middle, middle]                 # outer edge of what is open so far, left and right
		for ring in PANELS / 2:
			var o := clampf((e - 0.1 - 0.15 * ring) / 0.5, 0.0, 1.0)
			o = 1.0 + 2.2 * pow(o - 1.0, 3.0) + 1.2 * pow(o - 1.0, 2.0)      # swings a little too far, then locks
			if o <= 0.0:
				break
			var dim := Color.WHITE.lerp(Color(0.42, 0.36, 0.34), clampf(1.0 - o, 0.0, 1.0))
			for hand in [-1.0, 1.0]:
				var n := 0 if hand < 0.0 else 1
				_wall([middle + hand * wide * ring, middle + hand * wide * (ring + 1)], [hinge[n], hinge[n] + hand * wide * o], low - high * k, high, sink, middle, full, dim)
				hinge[n] += hand * wide * o
		if e > 0.25 and e < 0.95:                     # sparks where it locks
			for n in 3:
				var x := randf_range(hinge[0], hinge[1])
				var p := corner() + Vector2(x, clampf(low - high * (k + 1) - absf(x - middle) * 0.5 + sink, full.position.y, full.end.y)) * float(art.scale)
				draw_circle(p, randf_range(2.0, 5.0), Color(1.0, 0.65, 0.25, 0.35))
				draw_circle(p, randf_range(0.8, 1.8), Color(1.0, 0.95, 0.75))


## One panel: `from` are its two edges in the picture, `to` where they stand now.
func _wall(from: Array, to: Array, base: float, high: float, sink: float, middle: float, full: Rect2, tint: Color) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var size := texture.get_size()
	for c: Array in [[0, 1.0], [1, 1.0], [1, 0.0], [0, 0.0]]:
		var y := clampf(base - high * c[1] - absf(from[c[0]] - middle) * 0.5, full.position.y, full.end.y)
		uvs.append(Vector2(from[c[0]], y) / size)
		pts.append(corner() + Vector2(to[c[0]], y + sink) * float(art.scale))
	if absf(pts[0].y - pts[3].y) + absf(pts[1].y - pts[2].y) < 0.5 or absf(pts[0].x - pts[1].x) < 0.5:
		return
	draw_primitive(pts.slice(0, 3), PackedColorArray([tint, tint, tint]), uvs.slice(0, 3), texture)
	draw_primitive(PackedVector2Array([pts[0], pts[2], pts[3]]), PackedColorArray([tint, tint, tint]), PackedVector2Array([uvs[0], uvs[2], uvs[3]]), texture)


static var _bounds := {}

## Where the picture shows something, from the outline the rules use.
func _solid() -> Rect2:
	var key: String = building.side.house + building.kind
	if not _bounds.has(key):
		_bounds[key] = Rect2(texture.get_image().get_used_rect())
	return _bounds[key]


func _draw_lamps() -> void:
	if art.get("glow", false):
		var t := Art.texture("anim/%s_%s_glow" % [building.side.house, building.kind])
		_lamps.draw_texture_rect(t, Rect2(corner(), t.get_size() * art.scale), false)
	var parts: Array = art.get("anim", [])
	for i in parts.size():
		if parts[i].add:
			_part(_lamps, parts[i], _frame(parts[i], turn[i]), corner(), art.scale)


static func ghost(on: CanvasItem, house: String, kind: String, cell: Vector2i, tint: Color) -> void:
	var a := Art.building(house, kind)
	var t := Art.texture("buildings/%s_%s" % [house, kind])
	var at := Iso.to_screen(Vector2(cell)) + Vector2(a.origin[0], a.origin[1])
	for p: Dictionary in a.get("anim", []):
		if p.under:
			_part(on, p, 0, at, a.scale, tint)
	on.draw_texture_rect(t, Rect2(at, t.get_size() * a.scale), false, tint)
	for p: Dictionary in a.get("anim", []):
		if not p.under and not p.add:
			_part(on, p, 0, at, a.scale, tint)
