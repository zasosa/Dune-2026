class_name WormView
extends Node2D
## A sandworm: the ridge it pushes up while it moves, and the painted strike.

var worm: Worm
var game: Game
var ridge := Ridge.new()
var spray := Spray.new()
var _dust := 0.0
var _was := Worm.State.AWAY


func setup(w: Worm, g: Game) -> void:
	worm = w
	game = g
	ridge.worm = w
	ridge.z_index = -52
	g.add_child(ridge)
	spray.z_index = 44
	g.add_child(spray)


func _process(dt: float) -> void:
	position = Iso.to_screen(worm.pos) + Vector2(0, 2)      # just in front of its prey
	var open := game.sees(worm.pos)
	visible = worm.state == Worm.State.STRIKE and open
	ridge.visible = open
	_dust -= dt
	if worm.visible() and worm.state != Worm.State.STRIKE and _dust <= 0.0 and open:
		var hunting := worm.state == Worm.State.HUNT
		_dust = 0.05 if hunting else 0.14
		if worm.state == Worm.State.CALLED:      # the sand shakes, more and more
			hunting = true
			_dust = 0.03 + 0.02 * worm.clock
		var side := randf_range(-0.42, 0.42)
		spray.throw(Iso.to_screen(worm.pos + Vector2.from_angle(worm.heading + PI / 2) * side), Vector2(randf_range(-26, 26), randf_range(-14, 6)), randf_range(40, 95) if hunting else randf_range(20, 50), randf_range(10, 24))
	if worm.state == Worm.State.STRIKE and _was != Worm.State.STRIKE and open:
		for i in 14:
			var w := randf() * TAU
			var fast := randf_range(30, 190)
			spray.throw(position + Vector2(cos(w) * 46, sin(w) * 23), Vector2(cos(w) * fast, sin(w) * fast * 0.5), randf_range(60, 140), randf_range(10, 24))
		var hole := Hole.new()
		hole.position = position
		hole.z_index = -51
		game.add_child(hole)
	if worm.state == Worm.State.STRIKE and game.unit_views.has(worm.prey):      # down the throat, unless it got away
		game.unit_views[worm.prey].visible = worm.clock < 0.27 or worm.clock > Worm.BITE
	_was = worm.state
	queue_redraw()
	if worm.caller and worm.state == Worm.State.AWAY:      # came only for this
		set_process(false)
		get_tree().create_timer(6.0, false).timeout.connect(func():
			ridge.queue_free()
			spray.queue_free()
			queue_free())


func _draw() -> void:
	var t := worm.clock
	var d: Dictionary = Art.all().effects["worm_strike"]
	var size := Vector2(d.size[0], d.size[1])
	var n := mini(int(t * d.fps), int(d.frames) - 1)
	@warning_ignore("integer_division")
	var part := Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size)
	for picture in ["effects/worm_strike_shadow", "effects/worm_strike"]:
		draw_texture_rect_region(Art.texture(picture), Rect2(Vector2(d.offset[0], d.offset[1]) * d.scale, size * d.scale), part)


## The moving mound and the track that sinks back behind it.
class Ridge extends Node2D:
	var worm: Worm
	var track: Array = []                 # [place on the ground, age]
	static var blob: GradientTexture2D = soft()

	static func soft() -> GradientTexture2D:
		var t := GradientTexture2D.new()
		t.width = 128
		t.height = 64
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.gradient = Gradient.new()
		t.gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		t.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		return t

	func _process(dt: float) -> void:
		for p in track:
			p[1] += dt
		track = track.filter(func(p): return p[1] < 5.0)
		if worm.visible() and worm.state != Worm.State.STRIKE and (track.is_empty() or track[-1][0].distance_to(worm.pos) > 0.22):
			track.append([worm.pos, 0.0])
		queue_redraw()

	func _draw() -> void:
		var hunting := worm.state == Worm.State.HUNT
		var n := track.size()
		for i in n:
			var p: Array = track[i]
			var fade: float = 1.0 - p[1] / 5.0
			var fresh := 1.0 - smoothstep(0.0, 1.6, p[1])
			var at := Iso.to_screen(p[0])
			var s := Vector2(84, 42) * (0.7 + 0.45 * fresh) * (1.15 if hunting else 0.9)
			draw_texture_rect(blob, Rect2(at - s / 2 + Vector2(12, 9), s), false, Color(0.36, 0.19, 0.10, (0.24 + 0.22 * fresh) * fade))
			draw_texture_rect(blob, Rect2(at - s / 2, s * 0.94), false, Color(0.88, 0.68, 0.43, 0.62 * fade))
			draw_texture_rect(blob, Rect2(at - s * 0.40 - Vector2(4, 4), s * 0.62), false, Color(1.0, 0.92, 0.72, (0.22 + 0.42 * fresh) * fade))
		if n == 0 or track[-1][1] > 1.0:
			return
		for k in 3:                              # ripples that run ahead through the sand
			var w := fmod(k / 3.0 + Time.get_ticks_msec() / 900.0, 1.0)
			var pts := PackedVector2Array()
			for i in 15:
				pts.append(Iso.to_screen(worm.pos + Vector2.from_angle(worm.heading + (i - 7) * 0.16) * (0.5 + 1.1 * w)))
			draw_polyline(pts, Color(0.45, 0.26, 0.14, 0.42 * (1.0 - w)), 4.0, true)


## Sand thrown into the air that falls back down.
class Spray extends Node2D:
	var bits: Array = []                  # [ground place, speed along the ground, height, speed up, size, age]

	func throw(at: Vector2, along: Vector2, up: float, size: float) -> void:
		bits.append([at, along, 0.0, up, size, 0.0])

	func _process(dt: float) -> void:
		for b in bits:
			b[0] += b[1] * dt
			b[2] += b[3] * dt
			b[3] -= 420.0 * dt
			b[5] += dt
		bits = bits.filter(func(b): return b[2] > 0.0 or b[5] < 0.05)
		queue_redraw()

	func _draw() -> void:
		for b in bits:
			var s: float = b[4] * (1.0 + b[5] * 0.7)
			var a := clampf(1.5 - b[5] * 1.1, 0.0, 1.0)
			var at: Vector2 = b[0] - Vector2(0, b[2])
			draw_texture_rect(Ridge.blob, Rect2(at - Vector2(s, s) * 0.5 + Vector2(2, 3), Vector2(s, s)), false, Color(0.55, 0.35, 0.20, 0.45 * a))
			draw_texture_rect(Ridge.blob, Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s) * 0.92), false, Color(0.97, 0.82, 0.58, 0.8 * a))


## Churned sand that settles again.
class Hole extends Node2D:
	var age := 0.0

	func _process(dt: float) -> void:
		age += dt
		if age > 14.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := clampf(age * 3.0, 0.0, 1.0) * (1.0 - smoothstep(5.0, 14.0, age))
		var t := Art.texture("effects/worm_hole")
		draw_texture_rect(t, Rect2(-t.get_size() / 4.0, t.get_size() / 2.0), false, Color(1, 1, 1, a))
