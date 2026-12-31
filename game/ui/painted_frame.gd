class_name PaintedFrame
extends StyleBox
## Painted frames of each house for the side panel. The pictures are double size; corners stay as they are,
## edges and middle stretch.

var texture: Texture2D
var edge := 22.0                       ## width of the border in picture points
var zoom := 0.5
static var _made := {}


static func of(house: String, title: String, pad := Vector2(7, 5), zoom_by := 0.5) -> PaintedFrame:
	var key := "%s %s %s %s" % [house, title, pad, zoom_by]
	if not _made.has(key):
		var s := PaintedFrame.new()
		s.texture = Art.texture("panel/%s_%s" % [house, title])
		s.edge = 24.0 if title.begins_with("button") else 22.0
		s.zoom = zoom_by
		s.content_margin_left = pad.x
		s.content_margin_right = pad.x
		s.content_margin_top = pad.y
		s.content_margin_bottom = pad.y
		_made[key] = s
	return _made[key]


static func colors(house: String) -> Dictionary:
	return Art.all().panel[house]


## Puts the painted button in all its states on a button.
static func dress(b: Button, house: String, on := false) -> void:
	for state: Array in [["normal", "button_on" if on else "button"], ["hover", "button_on" if on else "button_hover"], ["pressed", "button_pressed"], ["disabled", "button_disabled"]]:
		b.add_theme_stylebox_override(state[0], of(house, state[1]))


func _draw(on: RID, rect: Rect2) -> void:
	var size := texture.get_size()
	var e := minf(edge * zoom, minf(rect.size.x, rect.size.y) / 2.0)
	var to_x := [rect.position.x, rect.position.x + e, rect.end.x - e, rect.end.x]
	var to_y := [rect.position.y, rect.position.y + e, rect.end.y - e, rect.end.y]
	var from_x := [0.0, edge, size.x - edge, size.x]
	var from_y := [0.0, edge, size.y - edge, size.y]
	for y in 3:
		for x in 3:
			texture.draw_rect_region(on, Rect2(to_x[x], to_y[y], to_x[x + 1] - to_x[x], to_y[y + 1] - to_y[y]), Rect2(from_x[x], from_y[y], from_x[x + 1] - from_x[x], from_y[y + 1] - from_y[y]))
