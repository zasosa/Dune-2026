class_name UnitView
extends Node2D

var unit: Unit
var art: Dictionary
var look := {}                        ## sheet name -> texture, size, offset, columns
var shake := 0.0


func setup(u: Unit) -> void:
	unit = u
	art = Art.unit(u.side.house, u.kind)
	for part: String in art.sheets:
		var s: Dictionary = art.sheets[part]
		look[part] = [Art.texture("units/%s_%s_%s" % [u.side.house, u.kind, part]), Vector2(s.size[0], s.size[1]), Vector2(s.offset[0], s.offset[1]), int(s.cols)]
	position = Iso.to_screen(u.pos)


func _process(dt: float) -> void:
	position = Iso.to_screen(unit.pos)
	shake = maxf(0.0, shake - dt * 5.0)
	queue_redraw()


## Frame 0 faces up the screen; frames then turn clockwise in even steps on the ground.
static func frame_of(angle: float, steps: int) -> int:
	return posmod(roundi((angle + PI * 0.75) / TAU * steps), steps)


func _part(part: String, frame: int, push := Vector2.ZERO) -> void:
	var l: Array = look[part]
	var size: Vector2 = l[1]
	@warning_ignore("integer_division")
	var from := Vector2(frame % l[3], frame / l[3]) * size
	draw_texture_rect_region(l[0], Rect2((l[2] + push) * art.scale, size * art.scale), Rect2(from, size))


func _draw() -> void:
	if unit.def.foot:
		var f := posmod(-frame_of(unit.facing, 8), 8)
		var n := f
		if unit.fired < 0.35 and unit.parked():
			n = 56 + f * 2 + (0 if unit.fired < 0.15 else 1)
		elif unit.moving():
			n = 8 + f * 6 + int(unit.walked * 5.0) % 6
		_part("body_shadow", n)
		_part("body", n)
		return
	var hull := frame_of(unit.facing, 32)
	_part("body_shadow", hull)
	var gun := frame_of(unit.aim, 32)
	if look.has("turret"):
		_part("turret_shadow", gun)
	_part("body", hull)
	if look.has("turret"):
		var kick := Vector2.ZERO
		if unit.fired < 0.16:
			kick = -Iso.to_screen(Vector2.from_angle(unit.aim)).normalized() * 6.0 * (1.0 - unit.fired / 0.16)
		_part("turret", gun, kick)
