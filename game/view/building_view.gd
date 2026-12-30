class_name BuildingView
extends Node2D

const RISE := 1.3
var building: Building
var art: Dictionary
var texture: Texture2D


func setup(b: Building) -> void:
	building = b
	art = Art.building(b.side.house, b.kind)
	texture = Art.texture("buildings/%s_%s" % [b.side.house, b.kind])
	# sorted by the lowest corner of the footprint
	position = Iso.to_screen(b.middle())


func corner() -> Vector2:
	return Iso.to_screen(Vector2(building.cell)) - position + Vector2(art.origin[0], art.origin[1])


func _process(_dt: float) -> void:
	if building.age < RISE + 0.2:
		queue_redraw()


func _draw() -> void:
	var size := texture.get_size()
	var part := clampf(building.age / RISE, 0.02, 1.0)
	var h := size.y * part
	draw_texture_rect_region(texture, Rect2(corner() + Vector2(0, (size.y - h) * art.scale), Vector2(size.x, h) * art.scale), Rect2(0, size.y - h, size.x, h))


static func ghost(on: CanvasItem, house: String, kind: String, cell: Vector2i, tint: Color) -> void:
	var a := Art.building(house, kind)
	var t := Art.texture("buildings/%s_%s" % [house, kind])
	on.draw_texture_rect(t, Rect2(Iso.to_screen(Vector2(cell)) + Vector2(a.origin[0], a.origin[1]), t.get_size() * a.scale), false, tint)
