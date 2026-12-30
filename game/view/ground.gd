class_name Ground
extends Node2D
## The painted ground. Only the pieces near the screen are kept in memory, so maps can be large.

var map: Dictionary
var chunk := 1024
var shown := {}
var loading := {}


func setup(m: Dictionary) -> void:
	map = m
	chunk = int(map.chunk)
	z_index = -100


static func path(m: Dictionary, c: Vector2i) -> String:
	return "res://art/ground/%s/g%d_%d.webp" % [m.name, c.x, c.y]


func origin() -> Vector2:
	return Vector2(-map.size * 64.0 - map.margin, -map.margin)


func show_area(area: Rect2, wait := false) -> void:
	var a := Rect2(area.position - origin(), area.size).grow(400)
	var from := Vector2i((a.position / chunk).floor()).clamp(Vector2i.ZERO, Vector2i(map.chunks[0] - 1, map.chunks[1] - 1))
	var to := Vector2i((a.end / chunk).floor()).clamp(Vector2i.ZERO, Vector2i(map.chunks[0] - 1, map.chunks[1] - 1))
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var c := Vector2i(x, y)
			if not shown.has(c) and not loading.has(c):
				loading[c] = true
				if not wait:
					ResourceLoader.load_threaded_request(path(map, c))
	for c: Vector2i in loading.keys():
		if wait or ResourceLoader.load_threaded_get_status(path(map, c)) == ResourceLoader.THREAD_LOAD_LOADED:
			var s := Sprite2D.new()
			s.texture = load(path(map, c)) if wait else ResourceLoader.load_threaded_get(path(map, c))
			s.centered = false
			s.position = origin() + Vector2(c * chunk)
			add_child(s)
			shown[c] = s
			loading.erase(c)
	for c: Vector2i in shown.keys():
		if c.x < from.x - 1 or c.y < from.y - 1 or c.x > to.x + 1 or c.y > to.y + 1:
			shown[c].queue_free()
			shown.erase(c)
