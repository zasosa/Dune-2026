class_name Pointer
extends RefCounted
## The mouse pointer: it shows what a click would do.

const SPOT := {"arrow": Vector2(3, 3), "repair": Vector2(27, 11)}

static var _now := ""


static func show(what: String) -> void:
	if what == _now or DisplayServer.get_name() == "headless":
		return
	_now = what
	Input.set_custom_mouse_cursor(load("res://art/pointers/%s.png" % what), Input.CURSOR_ARROW, SPOT.get(what, Vector2(20, 20)))
