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


static func make(kind: String, at: Vector2, scale_by := 1.0, speed := 0.0, up := 0.0) -> Fx:
	var d: Dictionary = Art.all().effects[kind]
	var f := Fx.new()
	f.texture = Art.texture("effects/" + kind)
	f.size = Vector2(d.size[0], d.size[1])
	f.cols = int(d.cols)
	f.count = int(d.frames)
	f.rate = speed if speed > 0.0 else float(d.fps)
	f.zoom = scale_by * float(d.get("scale", 1.0))
	f.rise = up
	f.offset = -Vector2(d.anchor[0], d.anchor[1]) if d.has("anchor") else -f.size / 2.0
	if d.get("add", false):
		f.material = glow()
	f.position = at
	return f


static var _glow: CanvasItemMaterial


static func glow() -> CanvasItemMaterial:
	if _glow == null:
		_glow = CanvasItemMaterial.new()
		_glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	return _glow


## Light of a blast on the ground around it, gone in a moment.
static func light(at: Vector2, wide: float, life := 0.35) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Art.texture("effects/light")
	s.material = glow()
	s.position = at
	s.scale = Vector2.ONE * wide / s.texture.get_width()
	s.modulate = Color(1.0, 0.66, 0.34, 0.9)
	s.ready.connect(func():
		var t := s.create_tween()
		t.tween_property(s, "modulate:a", 0.0, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		t.tween_callback(s.queue_free))
	return s


## A ring that spreads over the ground.
static func ring(at: Vector2, wide: float, life: float, color := Color(1.0, 0.9, 0.7)) -> Node2D:
	var n := Node2D.new()
	n.position = at
	var born := Time.get_ticks_msec()
	n.draw.connect(func():
		var t := clampf((Time.get_ticks_msec() - born) / 1000.0 / life, 0.0, 1.0)
		var p := PackedVector2Array()
		for i in 41:
			p.append(Vector2(cos(TAU * i / 40.0), sin(TAU * i / 40.0) * 0.5) * wide * 0.5 * (0.1 + 0.9 * sqrt(t)))
		n.draw_polyline(p, Color(color, 0.55 * (1.0 - t)), 5.0 * (1.0 - t) + 1.0, true))
	n.ready.connect(func():
		n.get_tree().process_frame.connect(n.queue_redraw)
		n.get_tree().create_timer(life, false).timeout.connect(n.queue_free))
	return n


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
