class_name Powers
extends Node2D
## What the heroes' powers look like: the circle where a worm will come up, shields, and how far a power reaches.

var game: Game
var dome := Dome.new()
var _hits: Array = []                  ## [hero, direction, age] where shots broke on a shield


func _ready() -> void:
	z_index = -41
	dome.powers = self
	dome.z_index = 46
	if not Art.all().effects.has("shield_dome"):
		dome.material = Fx.glow()
	add_child(dome)


func _process(dt: float) -> void:
	for h in _hits:
		h[2] += dt
	_hits = _hits.filter(func(h): return h[2] < 0.35)
	queue_redraw()
	dome.queue_redraw()


func hit(at: Vector2) -> void:
	for u in game.world.heroes.domes:
		if at.distance_to(u.pos) < u.def.traits.shield_radius + 0.8:
			_hits.append([u, (at - u.pos).angle(), 0.0])


static func oval(at: Vector2, tiles: float, from := 0.0, to := TAU, grow := 1.0) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in 65:
		var a := lerpf(from, to, i / 64.0)
		p.append(at + Vector2(cos(a) * 90.5, sin(a) * 45.25) * tiles * grow)
	return p


func _draw() -> void:
	var t := Time.get_ticks_msec() / 1000.0
	for w in game.world.heroes.calls:
		if w.state != Worm.State.CALLED or not game.sees(w.pos):
			continue
		var at := Iso.to_screen(w.pos)
		var left := clampf(w.clock / 4.0, 0.0, 1.0)
		var hot := Color(1.0, 0.36, 0.16) if w.caller != game.me else Color(1.0, 0.78, 0.3)
		draw_colored_polygon(oval(at, w.wide).slice(0, 64), Color(0.35, 0.15, 0.06, 0.22 + 0.2 * (1.0 - left)))
		draw_polyline(oval(at, w.wide), Color(0, 0, 0, 0.4), 6.0, true)
		draw_polyline(oval(at, w.wide), Color(hot, 0.95), 3.0, true)
		for i in 3:                              # rings that run together, faster towards the end
			var s := 1.0 - fmod(t * (0.7 + 1.1 * (1.0 - left)) + i / 3.0, 1.0)
			draw_polyline(oval(at, w.wide * s), Color(hot, 0.55 * s), 2.5, true)
		draw_arc_oval(at, w.wide * 1.14, left, Color(hot, 0.9))
	for u in game.world.heroes.domes:
		if not game.sees(u.pos) or Art.all().effects.has("shield_dome"):      # the painted one has its own edge
			continue
		var at := Iso.to_screen(u.at())
		var c := Color(0.62, 0.72, 1.0)
		var on := _strength(u)
		draw_colored_polygon(oval(at, u.def.traits.shield_radius * on).slice(0, 64), Color(c, 0.07))
		draw_polyline(oval(at, u.def.traits.shield_radius * on), Color(c, 0.55), 2.5, true)
	if game.tool == "power":
		var u := game.world.heroes.living(game.me)
		if u:
			draw_polyline(oval(Iso.to_screen(u.at()), u.def.traits.get("power_reach", 0.0)), Color(1.0, 0.86, 0.5, 0.5), 2.0, true)
			if game.world.heroes.power_of(u) == "call_worm":
				var tile := game.mouse_tile()
				var good := game.world.heroes.why_not(u, tile) == ""
				var at := Iso.center_on_screen(tile)
				var c := Color(1.0, 0.8, 0.35) if good else Color(1.0, 0.3, 0.2)
				draw_colored_polygon(oval(at, u.def.traits.swallow_radius).slice(0, 64), Color(c, 0.2))
				draw_polyline(oval(at, u.def.traits.swallow_radius), c, 2.5, true)


func draw_arc_oval(at: Vector2, tiles: float, part: float, c: Color) -> void:
	if part > 0.01:
		draw_polyline(oval(at, tiles, -PI / 2, -PI / 2 + TAU * part), c, 4.0, true)


static func _strength(u: Unit) -> float:
	var age: float = u.def.traits.shield_seconds - u.shield
	return minf(smoothstep(0.0, 0.3, age), smoothstep(0.0, 0.3, u.shield)) * 0.999 + 0.001


## The shield itself: a thin bubble over everyone inside. Painted sheets replace the drawn one when they are there.
class Dome extends Node2D:
	var powers: Powers

	func _sheet(title: String, at: Vector2, n: int, tint := Color.WHITE, tiles := 0.0) -> void:
		var d: Dictionary = Art.all().effects[title]
		var size := Vector2(d.size[0], d.size[1])
		@warning_ignore("integer_division")
		draw_texture_rect_region(Art.texture("effects/" + title), Rect2(at - Vector2(d.anchor[0], d.anchor[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size), tint)

	func _draw() -> void:
		var fx: Dictionary = Art.all().effects
		for u in powers.game.world.heroes.domes:
			if not powers.game.sees(u.pos):
				continue
			var at := Iso.to_screen(u.at())
			var r: float = u.def.traits.shield_radius
			var age: float = r * 0.0 + u.def.traits.shield_seconds - u.shield
			if fx.has("shield_dome"):
				var title := "shield_dome"
				var n := int(age * fx.shield_dome.fps) % int(fx.shield_dome.frames)
				if fx.has("shield_rise") and age * fx.shield_rise.fps < fx.shield_rise.frames:
					title = "shield_rise"
					n = int(age * fx.shield_rise.fps)
				elif fx.has("shield_fade") and u.shield * fx.shield_fade.fps < fx.shield_fade.frames:
					title = "shield_fade"
					n = clampi(int(fx.shield_fade.frames - u.shield * fx.shield_fade.fps), 0, int(fx.shield_fade.frames) - 1)
				_sheet(title, at, n)
			else:
				var on := Powers._strength(u)
				var wide := r * 90.5 * on
				var high := r * 74.0 * on
				for ring in 5:
					var p := PackedVector2Array()
					for i in 49:
						var a := PI + PI * i / 48.0
						p.append(at + Vector2(cos(a) * wide, sin(a) * high) * (1.0 - 0.035 * ring))
					for i in 49:
						var a := PI * i / 48.0
						p.append(at + Vector2(cos(a) * wide, sin(a) * wide * 0.5) * (1.0 - 0.035 * ring))
					draw_polyline(p, Color(0.55, 0.68, 1.0, 0.30 * (1.0 - ring / 5.0) * (0.85 + 0.15 * sin(age * 7.0 + ring))), 5.0, true)
		for h in powers._hits:
			var u: Unit = h[0]
			var r: float = u.def.traits.shield_radius
			var at: Vector2 = Iso.to_screen(u.at() + Vector2.from_angle(h[1]) * r) - Vector2(0, 26)
			if fx.has("shield_hit"):
				_sheet("shield_hit", at, mini(int(h[2] * fx.shield_hit.fps), int(fx.shield_hit.frames) - 1))
			else:
				draw_circle(at, 10.0 + 60.0 * h[2], Color(0.7, 0.8, 1.0, 0.7 * (1.0 - h[2] / 0.35)), false, 3.0, true)


## The ribbon behind a leaping hero. It follows the last stretch of the flight and fades after the landing.
class Streak extends Line2D:
	const LONG := 190.0
	var view: UnitView
	var _fade := 1.0
	var _way: Array[Vector2] = []

	func setup(v: UnitView) -> void:
		view = v
		texture = Art.texture("effects/leap_streak")
		texture_mode = Line2D.LINE_TEXTURE_STRETCH
		width = 44.0
		joint_mode = Line2D.LINE_JOINT_ROUND

	func _process(dt: float) -> void:
		var flying := is_instance_valid(view) and view.unit.alive and not view.unit.leap.is_empty()
		if flying:
			_way.append(Iso.to_screen(view.unit.at()) - Vector2(0, view.lift() + 22.0))
			var list := PackedVector2Array()
			var far := 0.0
			for i in range(_way.size() - 1, -1, -1):
				if i < _way.size() - 1:
					far += _way[i].distance_to(_way[i + 1])
				list.append(_way[i])
				if far > LONG:
					break
			list.reverse()
			points = list
		else:
			_fade -= dt / 0.25
			if _fade <= 0.0:
				queue_free()
		modulate.a = clampf(_fade, 0.0, 1.0)
