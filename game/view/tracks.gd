class_name Tracks
extends Node2D
## Tracks that vehicles press into the sand. The wind fills them after a while.

const LAST := 16.0                     ## seconds
const STEP := 0.2                      ## tiles between two marks
const WIDE := {"buggy": 0.15, "tank": 0.17, "launcher": 0.16, "harvester": 0.2}

var game: Game
var marks: Array = []                  # [left from, left to, right from, right to, time]
var _last := {}                        # unit -> place of its last mark
var _wait := 0.0


func _ready() -> void:
	z_index = -87


func _process(dt: float) -> void:
	_wait -= dt
	if _wait > 0.0:
		return
	_wait = 0.05
	var world := game.world
	for u in world.units:
		if u.def.foot:
			continue
		var p := u.shown
		var from: Vector2 = _last.get(u, p)
		if not _last.has(u):
			_last[u] = p
		var way := p - from
		if way.length() < STEP:
			continue
		_last[u] = p
		var c := Vector2i(p.floor())
		if way.length() > 1.0 or world.terrain[c.y][c.x] != "s" or world.concrete.has(c):
			continue
		for k in 2:
			var tail := Iso.to_screen(p - way.normalized() * 0.34 + way.normalized().orthogonal() * randf_range(-0.2, 0.2))
			game.dust.puff(tail, -Iso.to_screen(way.normalized()) * 0.16 + Vector2(randf_range(-9, 9), randf_range(-16, -4)), randf_range(20, 34) * (0.7 + 0.2 * u.speed))
		var side: Vector2 = way.normalized().orthogonal() * WIDE[u.kind]
		marks.append([Iso.to_screen(from + side), Iso.to_screen(p + side), Iso.to_screen(from - side), Iso.to_screen(p - side), world.time])
	while not marks.is_empty() and world.time - marks[0][4] > LAST:
		marks.pop_front()
	for u in _last.keys():
		if not u.alive:
			_last.erase(u)
	queue_redraw()


func _draw() -> void:
	var area := game.camera.area().grow(60)
	var dark := PackedVector2Array()
	var pale := PackedVector2Array()
	var faint := PackedColorArray()
	var tint := PackedColorArray()
	for m in marks:
		if not area.has_point(m[0]):
			continue
		var a: float = 0.34 * (1.0 - smoothstep(LAST * 0.35, LAST, game.world.time - m[4]))
		var across: Vector2 = (m[0] - m[2]).normalized() * 3.4
		var c := Color(0.36, 0.20, 0.10, a)
		for k in 4:                          # the treads
			for i in [0, 2]:
				var at: Vector2 = m[i].lerp(m[i + 1], (k + 0.5) / 4.0)
				dark.append(at - across)
				dark.append(at + across)
				tint.append(c)
		pale.append_array(m.slice(0, 4))
		faint.append(Color(c, a * 0.45))
		faint.append(Color(c, a * 0.45))
	if not dark.is_empty():
		draw_multiline_colors(pale, faint, 6.0)
		draw_multiline_colors(dark, tint, 1.8)
