class_name ViewCamera
extends Camera2D
## Arrow keys, screen edges, dragging with the middle button, wheel and trackpad gestures.

var map_size := 48
var speed := 1300.0
var goal_zoom := 1.0
var dragging := false
var edges := true
var side_space := 0.0                  ## width of the sidebar in screen units


func _process(dt: float) -> void:
	var d := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if edges and d == Vector2.ZERO and not dragging and get_window().has_focus():
		var m := get_viewport().get_mouse_position()
		var s := get_viewport_rect().size
		if m.x <= 3: d.x -= 1
		if m.x >= s.x - 4: d.x += 1
		if m.y <= 3: d.y -= 1
		if m.y >= s.y - 4: d.y += 1
	position += d * speed * dt / zoom.x
	var z := lerpf(zoom.x, goal_zoom, 1.0 - exp(-14.0 * dt))
	zoom = Vector2(z, z)
	offset.x = side_space / 2.0 / z
	_keep_inside()


func _keep_inside() -> void:
	var g := Iso.to_grid(position).clamp(Vector2(2, 2), Vector2(map_size - 2, map_size - 2))
	position = Iso.to_screen(g)


func look_at_tile(p: Vector2) -> void:
	position = Iso.to_screen(p)
	_keep_inside()


func zoom_by(f: float) -> void:
	goal_zoom = clampf(goal_zoom * f, 0.5, 1.6)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_MIDDLE:
			dragging = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.1)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(1.0 / 1.1)
	elif e is InputEventMouseMotion and dragging:
		position -= e.relative / zoom.x
	elif e is InputEventPanGesture:
		position += e.delta * 34.0 / zoom.x
	elif e is InputEventMagnifyGesture:
		zoom_by(e.factor)


func area() -> Rect2:
	var s := get_viewport_rect().size / zoom.x
	return Rect2(position + offset - s / 2.0, s)
