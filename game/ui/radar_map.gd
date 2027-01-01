class_name RadarMap
extends Control
## The battle map in the sidebar. Works only with a powered Radar Post.

var game: Game
var texture: Texture2D
var ping := Vector2.INF
var ping_age := 9.0
var held := false
var _field: Image                      # one point per tile with spice
var _field_shown: ImageTexture
var _next_look := 0.0
var _dark_shown: ImageTexture
var _dark_age := -1


func _ready() -> void:
	texture = load("res://art/ground/%s/minimap.webp" % game.map_name) if ResourceLoader.exists("res://art/ground/%s/minimap.webp" % game.map_name) else load("res://art/ground/%s/minimap.png" % game.map_name)


func works() -> bool:
	return game.world.over or (game.world.has(game.me, "radar") and not game.me.low_power() and game.me.radar_off <= 0.0)


func _process(dt: float) -> void:
	ping_age += dt
	_next_look -= dt
	queue_redraw()


func to_map(s: Vector2) -> Vector2:
	var n := game.world.size * 64.0
	return Vector2((s.x + n) / (n * 2.0) * size.x, s.y / n * size.y)


func _gui_input(e: InputEvent) -> void:
	if not works():
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		held = e.pressed
	var n := game.world.size * 64.0
	if (e is InputEventMouseButton or e is InputEventMouseMotion):
		var at := Vector2(e.position.x / size.x * n * 2.0 - n, e.position.y / size.y * n)
		if held:
			game.camera.position = at
		elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			game.order_at(at)


## The map as a clean diamond without its black corners.
static func diamond(on: CanvasItem, t: Texture2D, r: Rect2, tint := Color.WHITE) -> void:
	var p := PackedVector2Array()
	var uv := PackedVector2Array([Vector2(0.5, 0.012), Vector2(0.988, 0.5), Vector2(0.5, 0.988), Vector2(0.012, 0.5)])
	for q in uv:
		p.append(r.position + r.size * (Vector2(0.5, 0.5) + (q - Vector2(0.5, 0.5)) / 0.976))
	on.draw_colored_polygon(p, tint, uv, t)
	p.append(p[0])
	on.draw_polyline(p, Color(0.93, 0.72, 0.44, 0.55), 1.5, true)


func _spice() -> void:
	var n := game.world.size
	if _field == null:
		_field = Image.create(n, n, false, Image.FORMAT_RGBA8)
	_field.fill(Color(1.0, 0.47, 0.08, 0.0))
	for c: Vector2i in game.world.ember:
		_field.set_pixelv(c, Color(1.0, 0.47, 0.08, 0.95))
	if _field_shown == null:
		_field_shown = ImageTexture.create_from_image(_field)
	else:
		_field_shown.update(_field)


## One point for each tile, or for four tiles on large maps.
func _shroud() -> void:
	if _dark_age == Engine.get_process_frames() / 12:
		return
	@warning_ignore("integer_division")
	_dark_age = Engine.get_process_frames() / 12
	var n := game.world.size
	var i := game.me.index
	var lit := game.world.sight.lit[i]
	var known := game.world.sight.known[i]
	var by := 1 if n < 110 else 2
	@warning_ignore("integer_division")
	var m := n / by
	var data := PackedByteArray()
	data.resize(m * m * 2)
	for y in m:
		for x in m:
			var k := y * by * n + x * by
			var at := (y * m + x) * 2
			data[at] = 10
			data[at + 1] = 105 if lit[k] == 0 else 0
			if known[k] == 0:
				data[at + 1] = 255
	var image := Image.create_from_data(m, m, false, Image.FORMAT_LA8, data)
	if _dark_shown == null:
		_dark_shown = ImageTexture.create_from_image(image)
	else:
		_dark_shown.update(image)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.06, 0.04, 0.035, 0.92))
	if not works():
		var font := Look.theme().default_font
		var text := "Radar dark for %d seconds" % ceili(game.me.radar_off) if game.me.radar_off > 0.0 and game.world.has(game.me, "radar") else "Radar has no power" if game.world.has(game.me, "radar") else "Build a Radar Post to see the map"
		draw_string(font, Vector2(0, size.y / 2 + 6), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Look.DIM)
		return
	diamond(self, texture, Rect2(Vector2.ZERO, size))
	if _next_look <= 0.0:
		_next_look = 1.0
		_spice()
	var n := float(game.world.size)
	draw_set_transform_matrix(Transform2D(Vector2(size.x, size.y) / (2.0 * n), Vector2(-size.x, size.y) / (2.0 * n), Vector2(size.x / 2.0, 0)))
	draw_texture_rect(_field_shown, Rect2(0, 0, n, n), false)
	if game.fog_view and game.world.sight.on:          # black over the unknown, a shade over what is out of sight
		_shroud()
		draw_texture_rect(_dark_shown, Rect2(-1, -1, n + 2, n + 2), false)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for b: Building in game.world.buildings.filter(func(b): return b.side == game.me) + game.world.sight.enemy_buildings(game.me):
		var c := Vector2(b.cell)
		var f := Vector2(b.def.foot)
		var p := PackedVector2Array([to_map(Iso.to_screen(c - Vector2(0.4, 0.4))), to_map(Iso.to_screen(c + Vector2(f.x + 0.4, -0.4))), to_map(Iso.to_screen(c + f + Vector2(0.4, 0.4))), to_map(Iso.to_screen(c + Vector2(-0.4, f.y + 0.4)))])
		draw_colored_polygon(p, Catalog.HOUSES[b.side.house].color)
		p.append(p[0])
		draw_polyline(p, Color(Catalog.HOUSES[b.side.house].color.darkened(0.55), 0.8), 0.8, true)
	for u in game.world.units:
		if u.carried or not game.world.seen(u, game.me):
			continue
		var p := to_map(Iso.to_screen(u.shown))
		draw_circle(p, 2.3, Color(0.05, 0.03, 0.03, 0.8), true, -1.0, true)
		var as_side: Side = u.guise.side if not u.guise.is_empty() and u.side != game.me else u.side
		draw_circle(p, 1.5, Catalog.HOUSES[as_side.house].color.lightened(0.35), true, -1.0, true)
		if Heroes.is_hero(u) and as_side == u.side:
			draw_arc(p, 4.0, 0, TAU, 16, Catalog.HOUSES[u.side.house].color.lightened(0.6), 1.2, true)
	for a in game.world.air.filter(func(a): return game.world.seen(a, game.me)):                    # a small triangle for everything that flies
		var p := to_map(Iso.to_screen(a.shown))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -4), p + Vector2(3.4, 2.6), p + Vector2(-3.4, 2.6)]), Color(0.05, 0.03, 0.03, 0.8))
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -2.8), p + Vector2(2.3, 1.8), p + Vector2(-2.3, 1.8)]), Catalog.HOUSES[a.side.house].color.lightened(0.45))
	for w in game.world.worms + game.world.heroes.calls:
		if w.visible() and game.sees(w.pos):
			var p := to_map(Iso.to_screen(w.pos))
			var hot := w.state != Worm.State.ROAM
			draw_arc(p, 5.0, 0, TAU, 24, Color(1, 0.35, 0.2) if hot and int(ping_age * 5) % 2 == 0 else Color(1, 0.95, 0.8), 1.6, true)
	var a := game.camera.area()
	a.size.x -= Hud.WIDTH / game.camera.zoom.x
	var view := Rect2(to_map(a.position), to_map(a.end) - to_map(a.position)).intersection(Rect2(Vector2.ONE, size - Vector2(2, 2)))
	draw_rect(view, Color(1, 1, 1, 0.06))
	draw_rect(view, Color(1, 0.97, 0.9, 0.9), false, 1.2)
	if ping_age < 4.0 and int(ping_age * 5) % 2 == 0:
		draw_arc(to_map(Iso.to_screen(ping)), 10.0, 0, TAU, 24, Color(1, 0.3, 0.2), 2.5, true)
