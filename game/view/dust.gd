class_name Dust
extends Node2D
## Soft sand clouds behind vehicles.

const MOST := 700
var bits: Array = []                   # [place, drift, size, age, life, tint]


func puff(at: Vector2, drift: Vector2, size: float, life := 1.1, tint := Color(1.0, 0.90, 0.69)) -> void:
	if bits.size() < MOST:
		bits.append([at, drift, size, 0.0, life, tint])


func _process(dt: float) -> void:
	if bits.is_empty():
		return
	for b in bits:
		b[3] += dt
		b[0] += b[1] * dt * (1.0 - b[3] / b[4])
	bits = bits.filter(func(b): return b[3] < b[4])
	queue_redraw()


func _draw() -> void:
	for b in bits:
		var t: float = b[3] / b[4]
		var s: Vector2 = Vector2(1.0, 0.62) * b[2] * (0.55 + 0.9 * sqrt(t))
		var c: Color = b[5]
		c.a = 0.55 * smoothstep(0.0, 0.12, t) * (1.0 - t)
		draw_texture_rect(WormView.Ridge.blob, Rect2(b[0] - s * 0.5, s), false, c)
