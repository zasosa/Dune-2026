class_name AirView
extends UnitView
## An aircraft. Its shadow lies on the ground below it, further away the higher it is. In the air it is drawn above
## everything on the ground; on its pad it stands behind whatever is in front of the airfield.

const SHADOW := Vector2(0.63, -0.15)    ## where the shadow falls, per pixel of height

var craft: Aircraft
var glow: Node2D
var beat := randf() * 8.0              ## phase of the wings
var bob := randf() * TAU
var _spin := 0.0                       ## of the fans; they run down on the pad
var _pace := 0.0


func setup(u: Unit) -> void:
	unit = u
	craft = u as Aircraft
	art = Art.aircraft(u.side.house, u.kind)
	for part: String in art.get("sheets", {}):
		var s: Dictionary = art.sheets[part]
		look[part] = [Art.texture("units/%s_%s_%s" % [u.side.house, u.kind, part]), Vector2(s.size[0], s.size[1]), Vector2(s.offset[0], s.offset[1]), int(s.cols), float(s.get("zoom", 1))]
	steps = int(art.get("facings", 32))
	hull = u.facing
	if look.has("glow"):
		glow = Node2D.new()
		glow.material = Fx.glow()
		glow.draw.connect(func(): _part(glow, "glow", frame_of(hull, steps), _lift()))
		add_child(glow)
	_place()


## Pixels above the ground, relative to the node.
func _lift() -> Vector2:
	var up := craft.height()
	if craft.aloft():
		up += sin(Time.get_ticks_msec() / 1000.0 * 1.7 + bob) * 2.5 * craft.alt
	return Vector2(0, -up / art.get("scale", 1.0)) + _shift / art.get("scale", 1.0)


var _shift := Vector2.ZERO             ## from the node to the ground point, only on a pad


func _place() -> void:
	var at := Iso.to_screen(craft.at())
	position = at
	_shift = Vector2.ZERO
	if craft.home and craft.alt < 0.3 and craft.home.alive:
		position = Iso.to_screen(craft.home.middle()) + Vector2(0, 1.0 + craft.pad * 0.1)
		_shift = at - position
	z_index = 0 if craft.alt < 0.3 and craft.home else 40


func ground_point() -> Vector2:
	return Iso.to_screen(craft.at())


## Where the picture is, for marks and clicks.
func middle_on_screen() -> Vector2:
	return ground_point() - Vector2(0, craft.height())


func _process(dt: float) -> void:
	_place()
	if player and game:
		modulate.a = move_toward(modulate.a, 1.0 if game.world.seen(craft, player) else 0.0, dt * 4.0)
		visible = modulate.a > 0.01
	hull = lerp_angle(hull, craft.facing, 1.0 - exp(-dt / 0.07))
	var turning := craft.state == Aircraft.State.PAD
	beat = fposmod(beat + dt * (0.0 if turning else 14.0 if craft.moving() or craft.alt < 0.95 else 11.0), 8.0)
	if art.has("rotor"):
		_pace = move_toward(_pace, 0.0 if craft.state == Aircraft.State.PAD else 1.0, dt * 0.7)
		_spin = fposmod(_spin + art.rotor.fps * _pace * dt, float(art.rotor.frames))
	if glow:
		glow.modulate.a = (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.03 + bob)) if craft.aloft() else 0.0
		glow.queue_redraw()
	queue_redraw()


func _frame() -> int:
	return frame_of(hull, steps)


func _body() -> String:
	if look.has("w0"):                        # one sheet for each position of the wings, the last one folded
		var up := int(beat)
		return "w5" if craft.state == Aircraft.State.PAD else "w%d" % (up if up <= 4 else 8 - up)
	return "loaded" if craft.carrying() and look.has("loaded") else "body"


func muzzle() -> Vector2:
	if not art.has("muzzle"):
		return Vector2(0, -craft.height())
	var tips: Array = art.muzzle[frame_of(hull, steps)]
	var tip: Array = tips[shots_fired % tips.size()]
	shots_fired += 1
	return Vector2(tip[0], tip[1]) * art.scale - Vector2(0, craft.height())


func draw_shadow(on: CanvasItem) -> void:
	if modulate.a < 0.4:
		return
	if craft.alt < 0.02 and craft.home:
		return                                    # its pad is higher than the ground
	# the painted shadow of a loaded carryall holds the harvester too, as if that stood on the ground
	var loaded := _body() == "loaded"
	on.draw_set_transform(ground_point() + SHADOW * maxf(0.0, craft.height() - (_hang().y if loaded else 0.0)))
	if craft.carrying() and not loaded and _harvester():
		var h := _harvester()
		h.hull = hull
		h.part_shadow(on, _hang())
	if look.is_empty():
		_plain(on, Color.BLACK, Vector2.ZERO)
	else:
		_part(on, _body() + "_shadow", _frame())


func _harvester() -> UnitView:
	return game.unit_views.get(craft.load) if game and craft.load else null


## Where the harvester hangs, in pixels.
func _hang() -> Vector2:
	if not art.has("hang"):
		return Vector2(0, 16)
	var h: Array = art.hang[frame_of(hull, steps)] if art.hang[0] is Array else art.hang
	return Vector2(h[0], h[1]) * art.scale


func _draw() -> void:
	if craft.carrying() and _harvester():
		var h := _harvester()
		h.hull = hull
		h.part_body(self, _lift() * art.get("scale", 1.0) + _hang())
	if art.has("rotor"):
		var r: Dictionary = art.rotor
		var size := Vector2(r.size[0], r.size[1])
		var n := int(_spin) % int(r.frames)
		@warning_ignore("integer_division")
		var from := Vector2(n % int(r.cols), n / int(r.cols)) * size
		for spot: Array in art.rotors[frame_of(hull, steps)]:
			draw_texture_rect_region(Art.texture("units/%s_%s_rotor" % [unit.side.house, unit.kind]), Rect2((Vector2(spot[0], spot[1]) - Vector2(r.anchor[0], r.anchor[1]) + _lift()) * art.scale, size * art.scale), Rect2(from, size))
	if look.is_empty():
		_plain(self, Catalog.HOUSES[unit.side.house].color, _lift())
	else:
		_part(self, _body(), _frame(), _lift())


## Until its picture is painted: a simple flat shape.
func _plain(on: CanvasItem, color: Color, by: Vector2) -> void:
	var big := 1.0 if unit.kind == "carryall" else 0.7
	for shape: Array in [[Vector2(0.75, 0), Vector2(-0.6, 0.16), Vector2(-0.6, -0.16)], [Vector2(0.15, 0.8), Vector2(-0.3, 0.75), Vector2(-0.1, 0), Vector2(-0.3, -0.75), Vector2(0.15, -0.8), Vector2(0.2, 0)]]:
		var p := PackedVector2Array()
		for q: Vector2 in shape:
			p.append(Iso.to_screen(q.rotated(hull) * big) + by)
		on.draw_colored_polygon(p, color)
