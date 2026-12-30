class_name Shots
extends Node2D
## Draws everything in flight.

var world: World
var trail: Node2D
var _puff := 0.0


func _process(dt: float) -> void:
	_puff -= dt
	if _puff <= 0.0:
		_puff = 0.045
		for s in world.shots:
			if s.kind == "rocket":
				trail.add_child(Fx.make("puff", _place(s), 0.55, 14.0))
	queue_redraw()


static func _place(s: Dictionary) -> Vector2:
	var t := clampf(s.age / s.flight, 0.0, 1.0)
	var p := Iso.to_screen(s.from.lerp(s.to, t))
	var up: float = lerpf(s.height, 14.0, t)
	if s.kind == "rocket":
		up += sin(t * PI) * minf(40.0, s.flight * 40.0)
	return p - Vector2(0, up) + s.shift * (1.0 - t)


func _draw() -> void:
	for s in world.shots:
		var p := _place(s)
		match s.kind:
			"bullet":
				var d := Iso.to_screen(s.to - s.from).normalized()
				draw_line(p - d * 9.0, p + d * 9.0, Color(1.0, 0.86, 0.5), 2.0)
			"shell":
				var d := Iso.to_screen(s.to - s.from).normalized()
				draw_line(p - d * 16.0, p, Color(1.0, 0.7, 0.3, 0.45), 4.0)
				draw_circle(p, 3.5, Color(0.12, 0.08, 0.07))
				draw_circle(p, 2.0, Color(1.0, 0.8, 0.45))
			"rocket":
				var a := Art.all().effects["rocket"] as Dictionary
				var size := Vector2(a.size[0], a.size[1])
				var n := UnitView.frame_of((s.to - s.from).angle(), 32)
				@warning_ignore("integer_division")
				draw_texture_rect_region(Art.texture("effects/rocket"), Rect2(p - size * 0.45, size * 0.9), Rect2(Vector2(n % 8, n / 8) * size, size))
