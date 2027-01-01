class_name Shots
extends Node2D
## Draws everything in flight.

var world: World
var game: Game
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
			if s.kind in ["rocket", "siege"] and in_sight(s):
				trail.add_child(Fx.make("puff", _place(s), 0.6, 16.0))
	queue_redraw()


func in_sight(s: Dictionary) -> bool:
	return game == null or game.sees(s.from.lerp(s.to, clampf(s.age / s.flight, 0.0, 1.0)))


static func _place(s: Dictionary) -> Vector2:
	var t := clampf(s.age / s.flight, 0.0, 1.0)
	var p := Iso.to_screen(s.from.lerp(s.to, t))
	var up: float = lerpf(s.height, s.top, t)
	if s.kind == "siege":
		up += sin(t * PI) * minf(110.0, s.flight * 90.0)
	elif s.kind in ["rocket", "gas"]:
		up += sin(t * PI) * minf(40.0, s.flight * 40.0)
	return p - Vector2(0, up) + s.shift * (1.0 - t)


## A sheet with 32 facings; frame 0 points up the screen.
static func _sheet(on: CanvasItem, title: String, p: Vector2, facing: float, tint := Color.WHITE) -> void:
	var d := Art.all().effects[title] as Dictionary
	var size := Vector2(d.size[0], d.size[1])
	var n := UnitView.frame_of(facing, 32)
	@warning_ignore("integer_division")
	on.draw_texture_rect_region(Art.texture("effects/" + title), Rect2(p - Vector2(d.anchor[0], d.anchor[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size), tint)


func _draw() -> void:
	for s in world.shots:
		var body: String = {"shell": "shell", "rocket": "rocket", "siege": "rocket", "gas": "gas", "sonic": "sonic", "plasma": "plasma"}.get(s.kind, "")
		if body != "" and in_sight(s):
			var t: float = s.age / s.flight
			_sheet(self, body, _place(s), (s.to - s.from).angle(), Color(1, 1, 1, smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.85, 1.0, t))) if s.kind == "sonic" else Color.WHITE)


## Fire and tracers shine, so they are drawn on a layer of their own.
class Shine extends Node2D:
	var shots: Shots

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for s in shots.world.shots:
			if s.kind in ["gas", "sonic", "blade"] or not shots.in_sight(s):
				continue
			if s.kind == "dart":
				var green: bool = s.side.house == "v"
				var sheet := "dart_green" if green else "dart"
				Shots._sheet(self, sheet if Art.all().effects.has(sheet) else "bullet", Shots._place(s), (s.to - s.from).angle(), Color.WHITE if Art.all().effects.has(sheet) else Color(0.6, 1.0, 0.5))
				continue
			Shots._sheet(self, {"plasma": "plasma_glow", "siege": "rocket_fire", "bullet": "bullet", "shell": "shell_trail", "rocket": "rocket_fire"}[s.kind], Shots._place(s), (s.to - s.from).angle())
