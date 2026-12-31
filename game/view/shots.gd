class_name Shots
extends Node2D
## Draws everything in flight.

var world: World
var trail: Node2D
var _puff := 0.0


func _ready() -> void:
	var shine := Shine.new()
	shine.shots = self
	shine.material = Fx.glow()
	add_child(shine)


func _process(dt: float) -> void:
	_puff -= dt
	if _puff <= 0.0:
		_puff = 0.045
		for s in world.shots:
			if s.kind in ["rocket", "siege"]:
				trail.add_child(Fx.make("puff", _place(s), 0.6, 16.0))
	queue_redraw()


static func _place(s: Dictionary) -> Vector2:
	var t := clampf(s.age / s.flight, 0.0, 1.0)
	var p := Iso.to_screen(s.from.lerp(s.to, t))
	var up: float = lerpf(s.height, 14.0, t)
	if s.kind == "siege":
		up += sin(t * PI) * minf(110.0, s.flight * 90.0)
	elif s.kind in ["rocket", "gas"]:
		up += sin(t * PI) * minf(40.0, s.flight * 40.0)
	return p - Vector2(0, up) + s.shift * (1.0 - t)


## A sheet with 32 facings; frame 0 points up the screen.
static func _sheet(on: CanvasItem, title: String, p: Vector2, facing: float) -> void:
	var d := Art.all().effects[title] as Dictionary
	var size := Vector2(d.size[0], d.size[1])
	var n := UnitView.frame_of(facing, 32)
	@warning_ignore("integer_division")
	on.draw_texture_rect_region(Art.texture("effects/" + title), Rect2(p - Vector2(d.anchor[0], d.anchor[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size))


func _draw() -> void:
	for s in world.shots:
		var body: String = {"shell": "shell", "rocket": "rocket", "siege": "rocket", "gas": "gas" if Art.all().effects.has("gas") else "shell"}.get(s.kind, "")
		if body != "":
			_sheet(self, body, _place(s), (s.to - s.from).angle())


## Fire and tracers shine, so they are drawn on a layer of their own.
class Shine extends Node2D:
	var shots: Shots

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for s in shots.world.shots:
			if s.kind == "sonic" and not Art.all().effects.has("sonic"):
				_waves(s)
				continue
			if s.kind == "plasma" and not Art.all().effects.has("plasma"):
				var p := Shots._place(s)
				for r: float in [15.0, 10.0, 5.0]:
					draw_circle(p, r, Color(1.0, 0.45 + 0.03 * (15.0 - r), 0.2, 0.4), true, -1.0, true)
				continue
			if s.kind == "gas":
				continue
			Shots._sheet(self, {"sonic": "sonic", "plasma": "plasma", "siege": "rocket_fire", "bullet": "bullet", "shell": "shell_trail", "rocket": "rocket_fire"}[s.kind], Shots._place(s), (s.to - s.from).angle())

	## Arcs that run over the ground, one behind the other.
	func _waves(s: Dictionary) -> void:
		var way: Vector2 = s.to - s.from
		var dir := way.normalized()
		var front := way.length() * clampf(s.age / s.flight, 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.75, 1.0, s.age / s.flight)
		for k in 5:
			var far := front - k * 0.28
			if far <= 0.0:
				break
			var p := PackedVector2Array()
			for i in 13:
				var a := (i / 12.0 - 0.5) * 2.0
				p.append(Iso.to_screen(s.from + dir * (far - a * a * 0.22) + dir.orthogonal() * a * s.wide * minf(1.0, 0.35 + far * 0.4)) - Vector2(0, 14))
			draw_polyline(p, Color(0.72, 0.62, 1.0, 0.6 * fade * (1.0 - k / 5.0)), 5.0 - k * 0.7, true)
