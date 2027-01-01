class_name UnitView
extends Node2D

const SWAP := [0.80, 0.44]             ## seconds until the shimmer covers the Face Dancer and the picture changes: into the disguise, and out of it
const BEAT := 1.25                    ## seconds between two blows of a thumper, as in the rules

var unit: Unit
var game: Game
var player: Side                      ## who looks at the screen
var art: Dictionary
var look := {}                        ## sheet name -> texture, size, offset, columns
var shake := 0.0
var shots_fired := 0
var hull := 0.0                       ## where the hull points; without a turret it turns to aim
var gun := 0.0                        ## where the turret points
var steps := 32                       ## facings in the pictures
var rest := randf_range(0.0, 6.0)     ## seconds stood idle
var look_to := 0.0                    ## an idle turret glances around
var rock := 0.0                       ## the body dips when it brakes and rises when it pulls away
var dig := 0.0                        ## phase of the scoop
var _rock_speed := 0.0
var _speed := 0.0
var _fired := 9.0
var _face: Array = []                 ## house and kind it is drawn as
var pose_age := -1.0                  ## seconds into the gesture of a power, below 0 when there is none
var pose_hold := 0.0
var _swap := -1.0                     ## seconds until the picture changes


func setup(u: Unit) -> void:
	unit = u
	_dress(u.side.house, u.kind)
	hull = u.facing
	gun = u.aim
	position = Iso.to_screen(u.at())


func _dress(house: String, kind: String) -> void:
	art = Art.unit(house, kind)
	look = {}
	for part: String in art.sheets:
		var s: Dictionary = art.sheets[part]
		look[part] = [Art.texture("units/%s_%s" % [Art.unit_key(house, kind), part]), Vector2(s.size[0], s.size[1]), Vector2(s.offset[0], s.offset[1]), int(s.cols), float(s.get("zoom", 1))]
	steps = int(art.get("facings", 8 if unit.def.foot else 32))
	_face = [house, kind]


## The Face Dancer takes on a stolen face once the hand has passed over the mask. Its owner sees a green edge.
func _masquerade(dt: float) -> void:
	var want: Array = [unit.guise.side.house, unit.guise.kind] if not unit.guise.is_empty() else [unit.owner.house, unit.kind]
	if want == _face:
		_swap = -1.0
		return
	if _swap < 0.0:
		_swap = SWAP[1 if unit.guise.is_empty() else 0]
	_swap -= dt
	if _swap <= 0.0:
		_swap = -1.0
		_dress(want[0], want[1])
		pose_age = -1.0
		material = null
		if not unit.guise.is_empty() and unit.side == player:
			material = ShaderMaterial.new()
			material.shader = preload("res://view/outline.gdshader")


## The gesture that goes with a hero's power: start once, hold for a while, then the end.
func pose(hold: float) -> void:
	if look.has("power"):
		pose_age = 0.0
		pose_hold = hold


func _pose_time(part: String) -> float:
	return art.power.get(part, []).size() / float(art.power.fps[part]) if art.has("power") and art.power.has(part) else 0.0


func _power_frame() -> int:
	var p: Dictionary = art.power
	var n := int(look.power[3])
	var list: Array = p.start
	var i := int(pose_age * p.fps.start)
	if i >= list.size():
		var held := pose_age - _pose_time("start")
		if held < pose_hold and not p.get("hold", []).is_empty():
			list = p.hold
			i = int(held * p.fps.hold) % list.size()
		elif held < pose_hold:
			i = list.size() - 1
		else:
			list = p.get("end", [])
			i = int((held - pose_hold) * p.fps.get("end", 14))
			if i >= list.size():
				pose_age = -1.0
				return -1
	return frame_of(hull, steps) * n + int(list[i])


## How high a leaping hero is, in pixels.
func lift() -> float:
	return sin(clampf(unit.leap.age / Heroes.LEAP, 0.0, 1.0) * PI) * 78.0 if not unit.leap.is_empty() else 0.0


## Pulled down by a worm.
func sink() -> void:
	set_process(false)
	var t := create_tween()
	t.tween_property(self, "scale", Vector2(0.5, 0.15), 0.3)
	t.parallel().tween_property(self, "modulate:a", 0.0, 0.3)
	t.tween_callback(queue_free)


## Hidden soldiers are not drawn for the enemy, and only faintly for their owner. Gas leaves a green shine.
func _show(dt: float) -> void:
	var clear := 1.0
	if unit.hides() and player:
		clear = 0.55 if unit.side == player else (1.0 if unit.seen_by.has(player) else 0.0)
	if player and unit.side != player and game and not game.world.sight.sees(player, unit.cell):
		clear = 0.0
	modulate.a = move_toward(modulate.a, clear, dt * 3.0)
	visible = modulate.a > 0.01
	var tint := Color.WHITE
	if unit.gassed > 0.0 and (unit.gassed > 3.0 or fmod(unit.gassed, 0.5) > 0.25):     # flickers when it wears off
		tint = Color(0.8, 1.08, 0.7)
	self_modulate = self_modulate.lerp(tint, 1.0 - exp(-dt / 0.12))


func _process(dt: float) -> void:
	if unit.carried:                      # drawn by the carryall
		visible = false
		return
	_show(dt)
	position = Iso.to_screen(unit.at())
	if unit.def.traits.get("power", "") == "disguise":
		_masquerade(dt)
	if pose_age >= 0.0:
		pose_age += dt
		if unit.moving() or (unit.fired < 0.3 and unit.fired < _fired):
			pose_age = -1.0
	z_index = 40 if not unit.leap.is_empty() else 0
	var soft := 1.0 - exp(-dt / 0.07)
	var to := unit.facing
	if not look.has("turret") and not unit.def.foot and unit.parked() and unit.armed():
		to = unit.aim
	hull = lerp_angle(hull, to, soft)
	rest = rest + dt if unit.parked() and unit.target == null else 0.0
	if rest > 4.0:
		if randf() < dt * 0.35:
			look_to = randf_range(-0.7, 0.7)
	else:
		look_to = 0.0
	gun = rotate_toward(gun, unit.aim + look_to, dt * 0.8) if rest > 4.0 else lerp_angle(gun, unit.aim, soft)
	if not unit.def.foot:
		_speed = lerpf(_speed, unit.speed, 1.0 - exp(-dt / 0.25))
		if unit.fired < _fired and unit.def.shot != "bullet":
			_rock_speed -= 60.0
		_rock_speed += ((unit.speed - _speed) * -260.0 - rock * 170.0 - _rock_speed * 15.0) * minf(dt, 0.033)
		rock = clampf(rock + _rock_speed * minf(dt, 0.033), -3.5, 3.5)
	_fired = unit.fired
	if art.has("scoop"):                         # a begun stroke is finished before it drives on
		var n: float = art.scoop.phases
		if unit.job == "fill" and unit.order == Unit.Order.HARVEST and not unit.moving():
			dig = fposmod(dig + art.scoop.fps * dt, n)
		elif dig > 0.0:
			dig += art.scoop.fps * 1.5 * dt
			if dig >= n:
				dig = 0.0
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
	on.draw_texture_rect_region(l[0], Rect2((l[2] + push) * art.scale, size * art.scale * l[4]), Rect2(from, size))


func _soldier_frame() -> int:
	var f := frame_of(hull, steps)
	if art.has("clockwise"):                 # one row per facing: stand, fire, steps, idle
		var at := f * int(art.row)
		if unit.moving():                    # the step follows the ground covered, so feet do not slide
			return at + int(art.walk[int(unit.walked / float(art.cycle) * art.walk.size()) % art.walk.size()])
		var busy: float = unit.fuse if unit.fuse > 0.0 else unit.def.traits.get("thump_seconds", 0.0) - unit.planted if unit.planted > 0.0 else -1.0
		if busy >= 0.0 and art.fire.size() > 3:        # kneels and sets the device down
			return at + int(art.fire[mini(int(busy * 10.0), art.fire.size() - 1)])
		if unit.def.shot == "blade" and art.fire.size() > 4 and unit.fired < art.fire.size() / 12.0:      # one stroke
			return at + int(art.fire[int(unit.fired * 12.0)])
		if art.fire.size() == 4:             # aim; kick, settle
			if unit.fired < 0.25:
				return at + int(art.fire[1 + int(unit.fired * 12.0) % 3])
			if unit.target or unit.fired < 0.5:
				return at + int(art.fire[0])
			return at + int(art.idle[int(rest * float(art.idle_fps)) % art.idle.size()])
		if unit.fired < 0.36:                # one picture, or kick, settle and aim
			return at + int(art.fire[(1 + int(unit.fired / 0.12)) % 3 if art.fire.size() == 3 else 0])
		if unit.target:                      # aims
			return at + int(art.fire[0]) if art.fire.size() >= 3 else at
		return at + int(art.idle[int(rest * float(art.idle_fps)) % art.idle.size()])
	f = posmod(-f, 8)
	if unit.fired < 0.35 and unit.parked():
		return 56 + f * 2 + (0 if unit.fired < 0.15 else 1)
	return 8 + f * 6 + int(unit.walked * 5.0) % 6 if unit.moving() else f


## Where the gun sits, which on some vehicles is not the middle of the hull.
func _gun_place() -> Vector2:
	if not art.has("turret_offset"):
		return Vector2.ZERO
	var o: Array = art.turret_offset[frame_of(hull, steps)]
	return Vector2(o[0], o[1])


## Tip of the barrel relative to the unit, or INF if the picture does not say.
func muzzle() -> Vector2:
	if not art.has("muzzle"):
		return Vector2.INF
	var tips: Array = art.muzzle[frame_of(hull, steps) if unit.def.foot else frame_of(gun if look.has("turret") else hull, steps)]
	var tip: Array = tips[shots_fired % tips.size()]      # the tubes fire in turn
	shots_fired += 1
	return (Vector2(tip[0], tip[1]) + _gun_place()) * art.scale


## Drawn by the common shadow layer, so shadows never add up.
func draw_shadow(on: CanvasItem) -> void:
	if modulate.a < 0.4 or unit.carried:
		return
	on.draw_set_transform(position + AirView.SHADOW * lift())
	if _device(on, "thumper_planted_shadow"):
		return
	if unit.def.foot:
		var f := _power_frame() if pose_age >= 0.0 and look.has("power_shadow") else -1
		_part(on, "power_shadow" if f >= 0 else "body_shadow", f if f >= 0 else _soldier_frame())
		return
	_part(on, "body_shadow", frame_of(hull, steps))
	if look.has("turret_shadow"):
		_part(on, "turret_shadow", frame_of(gun, steps), _gun_place())


## The empty shell of a vehicle, hanging under a carryall.
func part_body(on: CanvasItem, at: Vector2) -> void:
	_part(on, "body", frame_of(hull, steps), at / art.scale)
	if look.has("scoop"):
		var f := frame_of(hull, steps)
		_part(on, "scoop", f * int(art.scoop.phases) + int(art.scoop.rest), Vector2(art.scoop.at[f][0], art.scoop.at[f][1]) + at / art.scale)
	if look.has("run"):
		_part(on, "run", frame_of(hull, steps) * int(art.phases), at / art.scale)


func part_shadow(on: CanvasItem, at: Vector2) -> void:
	_part(on, "body_shadow", frame_of(hull, steps), at / art.scale)


## Where a soldier puts down what they carry.
func set_down() -> Vector2:
	if not art.has("set_down"):
		return Vector2.ZERO
	var at: Array = art.set_down[frame_of(hull, steps)]
	return Vector2(at[0], at[1]) * art.scale


## The planted thumper: a loop of its hammer, once the man has set it down.
func _device(on: CanvasItem, part: String) -> bool:
	if unit.planted <= 0.0 or not Art.all().effects.has("thumper_planted") or unit.def.traits.thump_seconds - unit.planted < 0.8:
		return false
	var d: Dictionary = Art.all().effects[part]
	var size := Vector2(d.size[0], d.size[1])
	var n := int(fposmod(0.75 - unit.planted / BEAT, 1.0) * d.frames) % int(d.frames)      # frame 6 of 8 strikes with the beat
	@warning_ignore("integer_division")
	on.draw_texture_rect_region(Art.texture("effects/" + part), Rect2(set_down() - Vector2(d.anchor[0], d.anchor[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size))
	return true


func _draw() -> void:
	if _device(self, "thumper_planted"):
		return
	if unit.def.foot:
		var f := _power_frame() if pose_age >= 0.0 and look.has("power") else -1
		_part(self, "power" if f >= 0 else "body", f if f >= 0 else _soldier_frame(), Vector2(0, -lift() / art.scale))
		return
	var ahead := Iso.to_screen(Vector2.from_angle(hull)).normalized() * rock
	_part(self, "body", frame_of(hull, steps), ahead * 0.6)
	if look.has("scoop"):
		var f := frame_of(hull, steps)
		var n := int(art.scoop.phases)
		_part(self, "scoop", f * n + (int(dig) + int(art.scoop.rest)) % n, Vector2(art.scoop.at[f][0], art.scoop.at[f][1]) + ahead * 0.6)
	if look.has("run"):                          # tracks and wheels turn with the ground covered
		var n := int(art.phases)
		_part(self, "run", frame_of(hull, steps) * n + int(unit.walked / float(art.pitch) * n) % n, ahead * 0.6)
	if look.has("turret"):
		var kick := Vector2.ZERO
		if unit.fired < 0.16:
			kick = -Iso.to_screen(Vector2.from_angle(gun)).normalized() * 6.0 * (1.0 - unit.fired / 0.16)
		_part(self, "turret", frame_of(gun, steps), _gun_place() + kick + ahead)
	if unit.gassed > 0.0:
		var d: Dictionary = Art.all().effects.gassed
		var size := Vector2(d.size[0], d.size[1])
		var n := int(Time.get_ticks_msec() / 1000.0 * d.fps) % int(d.frames)
		@warning_ignore("integer_division")
		draw_texture_rect_region(Art.texture("effects/gassed"), Rect2(-Vector2(d.anchor[0], d.anchor[1]) * d.scale, size * d.scale), Rect2(Vector2(n % int(d.cols), n / int(d.cols)) * size, size), Color(1, 1, 1, 0.55 * minf(1.0, unit.gassed)))
