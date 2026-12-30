class_name Fx
extends Node2D
## A short picture sequence that removes itself.

var texture: Texture2D
var size := Vector2.ZERO
var cols := 8
var from := 0
var count := 1
var rate := 18.0
var age := 0.0
var zoom := 1.0
var rise := 0.0
var linger := 0.0
var offset := Vector2.ZERO


static func make(kind: String, at: Vector2, scale_by := 1.0, speed := 18.0, up := 0.0) -> Fx:
	var d: Dictionary = Art.all().effects[kind]
	var f := Fx.new()
	f.texture = Art.texture("effects/" + kind)
	f.size = Vector2(d.size[0], d.size[1])
	f.cols = int(d.cols)
	f.count = int(d.frames)
	f.rate = speed
	f.zoom = scale_by
	f.rise = up
	f.offset = -f.size / 2.0
	f.position = at
	return f


func _process(dt: float) -> void:
	age += dt
	position.y -= rise * dt
	var end := count / rate
	if age > end + linger:
		queue_free()
	elif age > end:
		modulate.a = 1.0 - (age - end) / linger
	queue_redraw()


func _draw() -> void:
	var n := from + mini(int(age * rate), count - 1)
	@warning_ignore("integer_division")
	draw_texture_rect_region(texture, Rect2(offset * zoom, size * zoom), Rect2(Vector2(n % cols, n / cols) * size, size))
