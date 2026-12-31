class_name Damage
extends Node2D
## Smoke and flames on a building that has lost half of its health or more.

var building: Building
var seen := 0.0
var _spots: Array[Vector2] = []


func setup(b: Building) -> void:
	building = b
	z_index = 2
	var r := RandomNumberGenerator.new()
	r.seed = b.cell.x * 977 + b.cell.y
	var solid := Art.bounds(b.strips)
	for i in 1 + mini(b.def.foot.x, 2):
		_spots.append(solid.position + Vector2((i + r.randf_range(0.35, 0.65)) / (1.0 + mini(b.def.foot.x, 2)), r.randf_range(0.42, 0.62)) * solid.size)


func _process(dt: float) -> void:
	var part := building.hp / building.max_hp()
	seen = move_toward(seen, clampf((0.5 - part) / 0.4, 0.0, 1.0) * 0.75 + 0.25 if part < 0.5 else 0.0, dt * 0.5)
	visible = seen > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	for i in _spots.size():
		var much := clampf(seen * _spots.size() - i, 0.0, 1.0)
		if much <= 0.0:
			continue
		if seen > 0.6:
			_loop("fire", _spots[i] + Vector2(4, 4), 2.1, i * 7, minf(1.0, (seen - 0.6) * 6.0))
		_loop("smoke", _spots[i], 1.5 + 1.0 * seen, i * 11, 0.95 * minf(1.0, much * 2.0))


func _loop(title: String, at: Vector2, zoom: float, from: int, strong: float) -> void:
	var d: Dictionary = Art.all().effects[title]
	var size := Vector2(d.size[0], d.size[1])
	var n := (int(Time.get_ticks_msec() * d.fps / 1000.0) + from) % int(d.frames)
	var k: float = zoom * d.scale
	@warning_ignore("integer_division")
	draw_texture_rect_region(Art.texture("effects/" + title), Rect2(at - Vector2(d.anchor[0], d.anchor[1]) * k, size * k), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size), Color(1, 1, 1, strong))
