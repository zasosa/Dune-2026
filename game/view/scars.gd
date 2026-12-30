class_name Scars
extends Node2D
## Craters and scorch marks that battles leave on the ground. They fade after a while.

const LAST := 150.0                    ## seconds until a mark is gone
const MOST := 120
var world: World
var marks: Array = []                  # [picture, place on screen, time it was made, mirrored]


func _ready() -> void:
	z_index = -88


func hit(p: Vector2) -> void:
	_add(p, "small")


func burn(p: Vector2) -> void:
	_add(p, "large" if randf() < 0.4 else "scorch")


func wreck(b: Building) -> void:
	for i in b.def.foot.x * b.def.foot.y:
		_add(Vector2(b.cell) + Vector2(randf() * b.def.foot.x, randf() * b.def.foot.y), "scorch")


func _add(p: Vector2, what: String) -> void:
	var c := Vector2i(p.floor())
	if not Rect2i(0, 0, world.size, world.size).has_point(c) or world.taken.has(c):
		return
	var ground: String = world.terrain[c.y][c.x]
	if ground == "c":
		return
	if world.concrete.has(c):              # slabs get black, but no holes
		what = "scorch"
	var picture := "marks/scorch%d" % randi_range(1, 3)
	if what != "scorch":
		picture = "marks/crater_%s_%s%d" % ["sand" if ground == "s" else "rock", what, randi_range(1, 2)]
	marks.append([Art.texture(picture), Iso.to_screen(p), world.time, randf() < 0.5 and what == "scorch"])
	if marks.size() > MOST:
		marks.pop_front()
	queue_redraw()


func _process(_dt: float) -> void:
	if not marks.is_empty() and Engine.get_process_frames() % 20 == 0:
		marks = marks.filter(func(m): return world.time - m[2] < LAST)
		queue_redraw()


func _draw() -> void:
	for m in marks:
		var size: Vector2 = m[0].get_size() / 2.0
		var left: float = 1.0 - smoothstep(LAST * 0.6, LAST, world.time - m[2])
		draw_set_transform(m[1], 0.0, Vector2(-1, 1) if m[3] else Vector2.ONE)
		draw_texture_rect(m[0], Rect2(-size / 2.0, size), false, Color(1, 1, 1, left))
