class_name Tracks
extends Node2D
## Tracks that vehicles press into the sand: two soft ruts with the marks of the treads. The wind fills them after a while.

const LAST := 22.0                     ## seconds
const STEP := 0.15                     ## tiles between two points
const WIDE := {"buggy": 0.15, "tank": 0.17, "launcher": 0.16, "harvester": 0.2, "sonic_tank": 0.17, "devastator": 0.2, "deviator": 0.16, "rocket_buggy": 0.15, "sand_crawler": 0.18}
const RUT := 4.2                       ## half the width of a rut on the screen

var game: Game
var marks: Array = []                  # [left from, right from, left to, right to, length so far, length then, time]
var _last := {}                        # unit -> [smoothed place, last point, way, left, right, length] of its rut
var _wait := 0.0
var _rut: ImageTexture


func _ready() -> void:
	z_index = -87
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	var im := Image.create(16, 16, true, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var side := absf(x - 7.5) / 8.0
			var bed := 0.42 * (1.0 - smoothstep(0.45, 1.0, side))
			var tread := 0.36 * (1.0 - smoothstep(0.55, 0.95, side)) * (0.5 + 0.5 * cos(TAU * (y - 2.5 * side) / 8.0))
			var rim := 0.30 * smoothstep(0.62, 0.86, side) * (1.0 - smoothstep(0.86, 1.0, side))
			var lit := x > 8                       # the sand pushed aside catches the light on one side
			im.set_pixel(x, y, Color(1.0, 0.92, 0.72, rim) if lit and rim > bed + tread else Color(0.34, 0.19, 0.10, bed + tread))
	im.generate_mipmaps()
	_rut = ImageTexture.create_from_image(im)


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.04
	var world := game.world
	for u in world.units:
		if u.def.foot:
			continue
		var p := u.shown
		if u.side != game.me and not game.sees(u.pos):
			_last.erase(u)
			continue
		if not _last.has(u):
			_last[u] = [p, p, Vector2.ZERO, null, null, 0.0]
		var l: Array = _last[u]
		l[0] = p if p.distance_to(l[0]) > 1.0 else (l[0] as Vector2).lerp(p, 0.45)
		var at: Vector2 = l[0]
		var way := at - (l[1] as Vector2)
		if way.length() < STEP:
			continue
		var c := Vector2i(at.floor())
		var dir := way.normalized()
		if way.length() > 1.0 or not Rect2i(0, 0, world.size, world.size).has_point(c) or world.terrain[c.y][c.x] != "s" or world.concrete.has(c):
			_last[u] = [at, at, Vector2.ZERO, null, null, 0.0]
			continue
		for k in 2:
			var tail := Iso.to_screen(p - dir * 0.34 + dir.orthogonal() * randf_range(-0.2, 0.2))
			game.dust.puff(tail, -Iso.to_screen(dir) * 0.16 + Vector2(randf_range(-9, 9), randf_range(-16, -4)), randf_range(20, 34) * (0.7 + 0.2 * u.speed))
		var over: Vector2 = (dir + l[2]).normalized().orthogonal() * WIDE[u.kind]
		var left := Iso.to_screen(at + over)
		var right := Iso.to_screen(at - over)
		var far: float = l[5] + Iso.to_screen(way).length()
		if l[3] != null:
			marks.append([l[3], l[4], left, right, l[5], far, world.time])
		_last[u] = [at, at, dir, left, right, fposmod(far, 1600.0)]
		if far >= 1600.0 and l[3] != null:
			marks[-1][4] = l[5] - 1600.0
			marks[-1][5] = far - 1600.0
	while not marks.is_empty() and world.time - marks[0][6] > LAST:
		marks.pop_front()
	for u in _last.keys():
		if not u.alive:
			_last.erase(u)
	queue_redraw()


func _draw() -> void:
	var area := game.camera.area().grow(60)
	var points := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tints := PackedColorArray()
	var order := PackedInt32Array()
	for m in marks:
		if not area.has_point(m[0]):
			continue
		var c := Color(1, 1, 1, 1.0 - smoothstep(LAST * 0.4, LAST, game.world.time - m[6]))
		var a0: Vector2 = (m[1] - m[0]).normalized() * RUT
		var a1: Vector2 = (m[3] - m[2]).normalized() * RUT
		for i in 2:
			var n := points.size()
			points.append_array([m[i] - a0, m[i] + a0, m[i + 2] + a1, m[i + 2] - a1])
			uvs.append_array([Vector2(0, m[4] / 16.0), Vector2(1, m[4] / 16.0), Vector2(1, m[5] / 16.0), Vector2(0, m[5] / 16.0)])
			tints.append_array([c, c, c, c])
			order.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	if not order.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), order, points, tints, uvs, PackedInt32Array(), PackedFloat32Array(), _rut.get_rid())
