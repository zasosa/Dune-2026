class_name Marks
extends Node2D
## Health bars, the selection box, order marks and the building about to be placed.

var game: Game
var pulses: Array = []
var _checked := Vector2i(-99, -99)
var _why := ""
var _check_again := 0.0


func pulse(at: Vector2, color: Color) -> void:
	pulses.append([at, color, 0.0])


func _process(dt: float) -> void:
	for p in pulses:
		p[2] += dt
	pulses = pulses.filter(func(p): return p[2] < 0.5)
	_check_again -= dt
	queue_redraw()


func _draw() -> void:
	for a in game.world.air:
		if not game.world.seen(a, game.me):
			continue
		var mine := a.side == game.me
		if game.selected.has(a) or game.hovered == a or a.hp < a.max_hp() * 0.99 or (mine and a.max_ammo() > 0 and a.ammo < a.max_ammo()):
			var at: Vector2 = game.unit_views[a].middle_on_screen() + Vector2(-26, Art.unit_box(a.kind).position.y - 7)
			_bar(at, 52.0, a.hp / a.max_hp())
			if mine:
				for i in a.max_ammo():         # one light for each rocket
					draw_circle(at + Vector2(6 + i * 9, 10), 3.2, Color(1.0, 0.7, 0.25) if i < a.ammo else Color(0.2, 0.15, 0.12, 0.8), true, -1.0, true)
	for u in game.world.units:
		if u.carried or not game.world.seen(u, game.me):
			continue
		if game.selected.has(u) or game.hovered == u or u.hp < u.max_hp() * 0.99:
			var b := Art.unit_box(u.kind)
			var w := 30.0 if u.def.foot else 52.0
			var at := Iso.to_screen(u.at()) + Vector2(-w / 2, b.position.y - 7)
			_bar(at, w, u.hp / u.max_hp())
			if u.kind == "harvester" and u.side == game.me:
				_bar(at + Vector2(0, 6), w, u.cargo / Catalog.FULL_LOAD, Color(1.0, 0.6, 0.15))
		if u.planted > 0.0 and u.side == game.me:
			_bar(Iso.to_screen(u.at()) + Vector2(-15, Art.unit_box(u.kind).position.y - 1), 30.0, u.planted / u.def.traits.thump_seconds, Color(0.4, 0.8, 1.0))
		if u.gassed > 0.0 and (u.side == game.me or u.owner == game.me):
			_bar(Iso.to_screen(u.at()) + Vector2(-26, Art.unit_box(u.kind).position.y - 1), 52.0, u.gassed / 12.0, Color(0.55, 1.0, 0.35))
	for b in game.world.buildings:
		if not game.world.sight.sees_building(game.me, b):
			continue
		var on := game.chosen == b or game.hovered == b
		if on or b.hp < b.max_hp() * 0.99 or b.repairing:
			var w: float = 60.0 * b.def.foot.x
			_bar(Vector2(b.bounds.get_center().x - w / 2, b.bounds.position.y - 10), w, b.hp / b.max_hp())
		if game.chosen == b:
			_foot(b.rect(), Color(0.75, 1.0, 0.65), 2.5)
			if b.rally.x >= 0:
				draw_dashed_line(Iso.center_on_screen(b.door) if b.door.x >= 0 else Iso.to_screen(b.middle()), Iso.center_on_screen(b.rally), Color(0.7, 1, 0.6, 0.8), 2.0, 9.0)
				draw_circle(Iso.center_on_screen(b.rally), 5.0, Color(0.7, 1, 0.6))
		if b.dark > 0.0 or b.stopped > 0.0:
			_text(b.bounds.get_center(), ("No power for %d s" if b.dark > 0.0 else "Stopped for %d s") % ceili(maxf(b.dark, b.stopped)), Color(1.0, 0.6, 0.4))
		elif b.repairing:
			_text(b.bounds.get_center(), "Repairing", Color(0.7, 1, 0.6))
	for p in pulses:
		var t: float = p[2] / 0.5
		var c: Color = p[1]
		c.a = 1.0 - t
		var pts := PackedVector2Array()
		for i in 33:
			pts.append(p[0] + Vector2(cos(TAU * i / 32.0) * 2.0, sin(TAU * i / 32.0)) * lerpf(20.0, 6.0, t))
		draw_polyline(pts, c, 3.0, true)
	if game.drag_from != Vector2.INF and game.drag_from.distance_to(game.drag_to) > 6.0:
		var r := Rect2(game.drag_from, Vector2.ZERO).expand(game.drag_to)
		draw_rect(r, Color(0.7, 1, 0.6, 0.10))
		draw_rect(r, Color(0.7, 1, 0.6, 0.9), false, 1.5 / game.camera.zoom.x)
	if game.placing != "":
		_draw_site()
	elif game.tool != "":
		_text(get_global_mouse_position() + Vector2(0, -24), {"attack": "Attack here", "sell": "Click a building to sell it", "repair": "Click a building to repair it", "power": _aim()}[game.tool], Color(1, 0.85, 0.6))


func _aim() -> String:
	var u := game.world.heroes.living(game.me)
	return PowerButton.AIMS.get(game.world.heroes.power_of(u), "") if u else ""


func _draw_site() -> void:
	var cell := game.site if game.site_wait > 0.0 else game.placing_cell()
	if cell != _checked or _check_again <= 0.0:
		_checked = cell
		_check_again = 0.4
		_why = game.world.why_not(game.placing, game.me, cell)
	var ok := _why == ""
	var foot: Vector2i = Catalog.info(game.placing).foot
	var slab := Catalog.SLABS.has(game.placing)
	var part := 1.0 if slab else game.world.coverage(game.placing, game.me, cell)
	var amber := ok and part < 1.0
	var core := Rect2i(cell, foot) if slab else World.core_of(game.placing, cell)
	for y in foot.y:
		for x in foot.x:
			var c := cell + Vector2i(x, y)
			var good := ok or (game.world.tile_buildable(c) and _why != "Build on solid rock" and not game.world.taken.has(c))
			var bare: bool = amber and core.has_point(c) and game.world.concrete.get(c) != game.me
			draw_colored_polygon(_diamond(Rect2i(c, Vector2i.ONE), 2.0), Color(1, 0.72, 0.15, 0.55) if good and bare else (Color(0.45, 1, 0.45, 0.35) if good else Color(1, 0.25, 0.2, 0.45)))
	if not slab:
		BuildingView.ghost(self, game.me.house, game.placing, cell, Color(1.0, 0.86, 0.5, 0.75) if amber else (Color(0.8, 1.0, 0.8, 0.75) if ok else Color(1.0, 0.45, 0.4, 0.6)))
	_foot(Rect2i(cell, foot), Color(1, 0.76, 0.25) if amber else (Color(0.6, 1, 0.55) if ok else Color(1, 0.35, 0.3)), 2.5)
	if amber:
		_text(Iso.to_screen(Vector2(cell) + Vector2(foot)) + Vector2(0, 26), "Starts with %d%% health, not fully on concrete" % roundi(100.0 * World.starting_health(100.0, part) / 100.0), Color(1, 0.85, 0.5))
	if not ok:
		_text(Iso.to_screen(Vector2(cell) + Vector2(foot)) + Vector2(0, 26), _why, Color(1, 0.75, 0.65))


func _diamond(r: Rect2i, inset := 0.0) -> PackedVector2Array:
	var p := Vector2(r.position)
	var s := Vector2(r.size)
	return PackedVector2Array([Iso.to_screen(p) + Vector2(0, inset), Iso.to_screen(p + Vector2(s.x, 0)) - Vector2(inset * 2, 0), Iso.to_screen(p + s) - Vector2(0, inset), Iso.to_screen(p + Vector2(0, s.y)) + Vector2(inset * 2, 0)])


func _foot(r: Rect2i, c: Color, w: float) -> void:
	var d := _diamond(r)
	d.append(d[0])
	draw_polyline(d, c, w, true)


func _bar(at: Vector2, w: float, part: float, color := Color.TRANSPARENT) -> void:
	part = clampf(part, 0.0, 1.0)
	if color == Color.TRANSPARENT:
		color = Color(0.45, 0.9, 0.35) if part > 0.6 else (Color(0.98, 0.78, 0.2) if part > 0.3 else Color(0.95, 0.28, 0.2))
	draw_rect(Rect2(at - Vector2(1.5, 1.5), Vector2(w + 3, 7)), Color(0.07, 0.045, 0.04, 0.82))
	draw_rect(Rect2(at, Vector2(w, 4)), Color(0.24, 0.17, 0.14, 0.9))
	draw_rect(Rect2(at, Vector2(w * part, 4)), color.darkened(0.12))
	draw_rect(Rect2(at, Vector2(w * part, 1.6)), color.lightened(0.35))
	for x in range(1, int(w / 10.0)):        # one notch for every ten points of width
		draw_rect(Rect2(at + Vector2(x * 10.0, 0), Vector2(1, 4)), Color(0.07, 0.045, 0.04, 0.55))


func _text(at: Vector2, text: String, color: Color) -> void:
	var font := ThemeDB.get_project_theme().default_font if ThemeDB.get_project_theme() else ThemeDB.fallback_font
	var size := int(22 / game.camera.zoom.x)
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string_outline(font, at - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0.08, 0.04, 0.03, 0.9))
	draw_string(font, at - Vector2(w / 2, 0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
