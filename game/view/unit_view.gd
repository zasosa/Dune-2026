class_name UnitView
extends Node2D

var unit: Unit
var art: Dictionary
var look := {}                        ## sheet name -> texture, size, offset, columns
var shake := 0.0
var shots_fired := 0
var hull := 0.0                       ## where the hull points; without a turret it turns to aim


func setup(u: Unit) -> void:
	unit = u
	art = Art.unit(u.side.house, u.kind)
	for part: String in art.sheets:
		var s: Dictionary = art.sheets[part]
		look[part] = [Art.texture("units/%s_%s_%s" % [u.side.house, u.kind, part]), Vector2(s.size[0], s.size[1]), Vector2(s.offset[0], s.offset[1]), int(s.cols)]
	hull = u.facing
	position = Iso.to_screen(u.pos)


## Pulled down by a worm.
func sink() -> void:
	set_process(false)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(0.5, 0.15), 0.3)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(queue_free)


func _process(dt: float) -> void:
	position = Iso.to_screen(unit.pos)
	if look.has("turret") or unit.def.foot:
		hull = unit.facing
	else:
		hull = rotate_toward(hull, unit.aim if unit.parked() and unit.def.damage > 0 else unit.facing, dt * 7.0)
	shake = maxf(0.0, shake - dt * 5.0)
	queue_redraw()


## Frame 0 faces up the screen; frames then turn clockwise in even steps on the ground.
static func frame_of(angle: float, steps: int) -> int:
	return posmod(roundi((angle + PI * 0.75) / TAU * steps), steps)


func _part(on: CanvasItem, part: String, frame: int, push := Vector2.ZERO) -> void:
	var l: Array = look[part]
	var size: Vector2 = l[1]
	@warning_ignore("integer_division")
	var from := Vector2(frame % l[3], frame / l[3]) * size
	on.draw_texture_rect_region(l[0], Rect2((l[2] + push) * art.scale, size * art.scale), Rect2(from, size))


func _soldier_frame() -> int:
	var f := frame_of(unit.facing, 8)
	if art.has("clockwise"):                 # one row per facing: stand, fire, six steps
		if unit.fired < 0.3 and unit.parked():
			return f * 8 + 1
		return f * 8 + (2 + int(unit.walked * 5.0) % 6 if unit.moving() else 0)
	f = posmod(-f, 8)
	if unit.fired < 0.35 and unit.parked():
		return 56 + f * 2 + (0 if unit.fired < 0.15 else 1)
	return 8 + f * 6 + int(unit.walked * 5.0) % 6 if unit.moving() else f


## Where the gun sits, which on some vehicles is not the middle of the hull.
func _gun_place() -> Vector2:
	if not art.has("turret_offset"):
		return Vector2.ZERO
	var o: Array = art.turret_offset[frame_of(hull, 32)]
	return Vector2(o[0], o[1])


## Tip of the barrel relative to the unit, or INF if the picture does not say.
func muzzle() -> Vector2:
	if not art.has("muzzle"):
		return Vector2.INF
	var tips: Array = art.muzzle[frame_of(unit.facing, 8) if unit.def.foot else frame_of(unit.aim if look.has("turret") else hull, 32)]
	var tip: Array = tips[shots_fired % tips.size()]      # the tubes fire in turn
	shots_fired += 1
	return (Vector2(tip[0], tip[1]) + _gun_place()) * art.scale


## Drawn by the common shadow layer, so shadows never add up.
func draw_shadow(on: CanvasItem) -> void:
	on.draw_set_transform(position)
	if unit.def.foot:
		_part(on, "body_shadow", _soldier_frame())
		return
	_part(on, "body_shadow", frame_of(hull, 32))
	if look.has("turret_shadow"):
		_part(on, "turret_shadow", frame_of(unit.aim, 32), _gun_place())


func _draw() -> void:
	if unit.def.foot:
		_part(self, "body", _soldier_frame())
		return
	_part(self, "body", frame_of(hull, 32))
	if look.has("turret"):
		var kick := Vector2.ZERO
		if unit.fired < 0.16:
			kick = -Iso.to_screen(Vector2.from_angle(unit.aim)).normalized() * 6.0 * (1.0 - unit.fired / 0.16)
		_part(self, "turret", frame_of(unit.aim, 32), _gun_place() + kick)
