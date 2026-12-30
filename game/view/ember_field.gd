class_name EmberField
extends Node2D
## Ember crystals and rock needles.

var world: World
var tiles := {}


func setup(w: World) -> void:
	world = w
	z_index = -90
	for c in world.ember:
		_show(c)


func _process(_dt: float) -> void:
	for c in world.ember_changed:
		_show(c)
	world.ember_changed.clear()


func _show(c: Vector2i) -> void:
	var left: float = world.ember.get(c, 0.0)
	if left <= 0.0:
		if tiles.has(c):
			tiles[c].queue_free()
			tiles.erase(c)
		return
	if not tiles.has(c):
		var s := Sprite2D.new()
		var kind := "ember%d" % (1 + posmod(c.x * 7 + c.y * 13, 4))
		var d: Dictionary = Art.all().effects[kind]
		s.texture = Art.texture("effects/" + kind)
		s.region_enabled = true
		s.position = Iso.center_on_screen(c) + Vector2(posmod(c.x * 37 + c.y * 11, 17) - 8, posmod(c.x * 19 + c.y * 5, 9) - 4)
		s.scale = Vector2.ONE * 0.98
		s.set_meta("size", Vector2(d.size[0], d.size[1]))
		add_child(s)
		tiles[c] = s
	var stage := clampi(int(left / 5.0), 0, 11)
	var size: Vector2 = tiles[c].get_meta("size")
	tiles[c].region_rect = Rect2(Vector2(stage % 8, floorf(stage / 8.0)) * size, size)
