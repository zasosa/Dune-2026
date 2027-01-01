class_name Rings
extends Node2D
## Selection marks on the ground, under the units.

var game: Game


func _process(_dt: float) -> void:
	queue_redraw()


func _draw() -> void:
	for u in game.selected:
		if u is Aircraft:                       # a mark on the ground, and a line up to it
			_ring(Iso.to_screen(u.at()), 0.4, Color(0.75, 1.0, 0.65))
			draw_dashed_line(Iso.to_screen(u.at()), game.unit_views[u].middle_on_screen(), Color(0.75, 1.0, 0.65, 0.35), 1.5, 6.0)
			continue
		_ring(Iso.to_screen(u.at()), 0.30 if u.def.foot else (0.62 if u.kind == "harvester" else 0.5), Color(0.75, 1.0, 0.65))
	if game.hovered is Unit and not game.selected.has(game.hovered):
		_ring(Iso.to_screen(game.hovered.at()), 0.30 if game.hovered.def.foot else 0.5, Color(1, 1, 1, 0.5) if game.hovered.side == game.me or game.world.fooled(game.hovered, game.me) else Color(1, 0.35, 0.25, 0.8))


func _ring(at: Vector2, tiles: float, color: Color) -> void:
	var p := PackedVector2Array()
	for i in 41:
		var a := TAU * i / 40.0
		p.append(at + Vector2(cos(a) * 90.5 * tiles, sin(a) * 45.25 * tiles))
	draw_polyline(p, Color(0, 0, 0, 0.45 * color.a), 4.5, true)
	draw_polyline(p, color, 2.0, true)
