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
			if s.kind == "rocket":
				trail.add_child(Fx.make("puff", _place(s), 0.6, 16.0))
	queue_redraw()


static func _place(s: Dictionary) -> Vector2:
	var t := clampf(s.age / s.flight, 0.0, 1.0)
	var p := Iso.to_screen(s.from.lerp(s.to, t))
	var up: float = lerpf(s.height, 14.0, t)
	if s.kind == "rocket":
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
		if s.kind != "bullet":
			_sheet(self, s.kind, _place(s), (s.to - s.from).angle())


## Fire and tracers shine, so they are drawn on a layer of their own.
class Shine extends Node2D:
	var shots: Shots

	func _process(_dt: float) -> void:
		queue_redraw()

	func _draw() -> void:
		for s in shots.world.shots:
			Shots._sheet(self, {"bullet": "bullet", "shell": "shell_trail", "rocket": "rocket_fire"}[s.kind], Shots._place(s), (s.to - s.from).angle())
