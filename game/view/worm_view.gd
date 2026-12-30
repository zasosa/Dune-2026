class_name WormView
extends Node2D
## A sandworm: the ridge it pushes up while it moves, and the strike. Uses the painted strike if there is one.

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
	visible = worm.state == Worm.State.STRIKE
	_dust -= dt
	if worm.visible() and worm.state != Worm.State.STRIKE and _dust <= 0.0:
		var hunting := worm.state == Worm.State.HUNT
		_dust = 0.05 if hunting else 0.14
		var side := randf_range(-0.42, 0.42)
		spray.throw(Iso.to_screen(worm.pos + Vector2.from_angle(worm.heading + PI / 2) * side), Vector2(randf_range(-26, 26), randf_range(-14, 6)), randf_range(40, 95) if hunting else randf_range(20, 50), randf_range(10, 24))
	if worm.state == Worm.State.STRIKE and _was != Worm.State.STRIKE:
		for i in 110:
			var w := randf() * TAU
			var fast := randf_range(30, 190)
			spray.throw(position + Vector2(cos(w) * 46, sin(w) * 23), Vector2(cos(w) * fast, sin(w) * fast * 0.5), randf_range(90, 330), randf_range(12, 38))
		var hole := Hole.new()
		hole.position = position
		hole.z_index = -51
		game.add_child(hole)
	_was = worm.state
	queue_redraw()


func _draw() -> void:
	var t := worm.clock
	if Art.all().effects.has("worm_strike"):
		var d: Dictionary = Art.all().effects["worm_strike"]
		var size := Vector2(d.size[0], d.size[1])
		var n := mini(int(t * d.fps), int(d.frames) - 1)
		@warning_ignore("integer_division")
		draw_texture_rect_region(Art.texture("effects/worm_strike"), Rect2(Vector2(d.offset[0], d.offset[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size))
		return
	# stand-in: a ringed neck with a round mouth that shuts over the prey
	var up := smoothstep(0.0, 0.42, t) * (1.0 - smoothstep(1.0, 1.75, t))
	var open := 1.0 - smoothstep(Worm.BITE - 0.18, Worm.BITE + 0.06, t)
	var tall := 170.0 * up
	if tall < 4.0:
		return
	var ink := Color(0.17, 0.09, 0.07)
	var top := Vector2.ZERO
	var rings := 15
	for i in rings:
		var k := i / (rings - 1.0)
		var wide := 50.0 + 5.0 * sin(k * PI) + (17.0 * open - 16.0 * (1.0 - open)) * smoothstep(0.62, 1.0, k)
		top = Vector2(sin(k * 2.6 + t * 2.2) * 9.0 * k, -tall * k)
		_oval(top, Vector2(wide + 2.5, wide * 0.5 + 2.5), ink)
		for s in 6:                              # dark on the right, light on the left
			var q := s / 5.0
			_oval(top + Vector2(-wide * 0.20 * q, -wide * 0.03 * q), Vector2(wide * (1.0 - 0.20 * q), wide * 0.5 * (1.0 - 0.10 * q)), Color(0.47, 0.30, 0.22).lerp(Color(0.90, 0.72, 0.52), q))
	var mouth := lerpf(7.0, 56.0, open)
	for s in 7:
		var q := s / 6.0
		_oval(top + Vector2(0, 5.0 * q), Vector2(mouth, mouth * 0.5) * (1.0 - 0.62 * q), Color(0.66, 0.27, 0.22).lerp(Color(0.09, 0.02, 0.03), sqrt(q)))
	for row in 2:
		for i in 22:
			var a := TAU * (i + row * 0.5) / 22.0
			var r := mouth * (0.97 - 0.27 * row)
			var out := top + Vector2(cos(a) * r, sin(a) * r * 0.5 + 2.0 * row)
			var into := top + Vector2(cos(a) * r * 0.70, sin(a) * r * 0.35 + 3.0 + 2.0 * row)
			var w := Vector2(-sin(a), cos(a) * 0.5) * mouth * 0.075
			draw_colored_polygon(PackedVector2Array([out - w, out + w, into]), Color(0.97, 0.92, 0.80).darkened(0.22 * row))
	# sand heaped around the foot
	for i in 15:
		var a := PI * i / 14.0
		var c := Vector2(cos(a) * 62.0, sin(a) * 25.0 + 3)
		draw_texture_rect(Ridge.blob, Rect2(c - Vector2(34, 19), Vector2(68, 38)), false, Color(0.93, 0.75, 0.50))


func _oval(at: Vector2, r: Vector2, c: Color) -> void:
	var p := PackedVector2Array()
	for i in 24:
		p.append(at + Vector2(cos(TAU * i / 24.0) * r.x, sin(TAU * i / 24.0) * r.y))
	draw_colored_polygon(p, c)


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
		if Art.all().effects.has("worm_hole"):
			var t := Art.texture("effects/worm_hole")
			draw_texture_rect(t, Rect2(-t.get_size() / 4.0, t.get_size() / 2.0), false, Color(1, 1, 1, a))
			return
		draw_texture_rect(Ridge.blob, Rect2(-110, -55, 220, 110), false, Color(0.45, 0.27, 0.15, 0.55 * a))
		draw_texture_rect(Ridge.blob, Rect2(-62, -30, 124, 58), false, Color(0.25, 0.13, 0.08, 0.6 * a))
