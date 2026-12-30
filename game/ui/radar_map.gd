class_name RadarMap
extends Control
## The battle map in the sidebar. Works only with a powered Radar Post.

var game: Game
var texture: Texture2D
var ping := Vector2.INF
var ping_age := 9.0
var held := false


func _ready() -> void:
	texture = load("res://art/ground/%s/minimap.webp" % game.map_name) if ResourceLoader.exists("res://art/ground/%s/minimap.webp" % game.map_name) else load("res://art/ground/%s/minimap.png" % game.map_name)


func works() -> bool:
	return game.world.over or (game.world.has(game.me, "radar") and not game.me.low_power())


func _process(dt: float) -> void:
	ping_age += dt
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


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Look.INK)
	if not works():
		var font := Look.theme().default_font
		var text := "Radar has no power" if game.world.has(game.me, "radar") else "Build a Radar Post to see the map"
		draw_string(font, Vector2(0, size.y / 2 + 6), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 20, Look.DIM)
	else:
		draw_texture_rect(texture, Rect2(Vector2.ZERO, size), false)
		for c: Vector2i in game.world.ember:
			draw_rect(Rect2(to_map(Iso.center_on_screen(c)) - Vector2(1, 1), Vector2(3, 2)), Color(1.0, 0.45, 0.05, 0.9))
		for b in game.world.buildings:
			var p := to_map(Iso.to_screen(b.middle()))
			var s: Vector2 = Vector2(4.5, 3.0) * b.def.foot.x
			draw_rect(Rect2(p - s / 2 - Vector2.ONE, s + Vector2(2, 2)), Look.INK)
			draw_rect(Rect2(p - s / 2, s), Catalog.HOUSES[b.side.house].color)
		for u in game.world.units:
			var p := to_map(Iso.to_screen(u.pos))
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Look.INK)
			draw_rect(Rect2(p - Vector2(1.5, 1.5), Vector2(3, 3)), Catalog.HOUSES[u.side.house].color.lightened(0.25))
		for w in game.world.worms:
			if w.visible():
				var p := to_map(Iso.to_screen(w.pos))
				var hot := w.state != Worm.State.ROAM
				draw_arc(p, 5.0, 0, TAU, 16, Color(1, 0.35, 0.2) if hot and int(ping_age * 5) % 2 == 0 else Color(1, 0.95, 0.8), 2.0)
		var a := game.camera.area()
		a.size.x -= Hud.WIDTH / game.camera.zoom.x
		draw_rect(Rect2(to_map(a.position), to_map(a.end) - to_map(a.position)).intersection(Rect2(Vector2.ONE, size - Vector2(2, 2))), Color(1, 1, 1, 0.9), false, 1.5)
		if ping_age < 4.0 and int(ping_age * 5) % 2 == 0:
			draw_arc(to_map(Iso.to_screen(ping)), 10.0, 0, TAU, 24, Color(1, 0.3, 0.2), 2.5)
	draw_rect(Rect2(Vector2.ZERO, size), Look.EDGE, false, 1.0)
