class_name Concrete
extends Node2D
## Concrete slabs, one flat picture per tile, on the ground below everything else, and the drifted sand
## around buildings of the house that does not pave.

const COUNT := 9
const SIDES: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]
var world: World
var side: Side                          ## who looks at it
var _slabs := {}                        ## tile -> side, as far as the player has seen them
var _count := -1


func setup(w: World, who: Side) -> void:
	world = w
	side = who
	w.sight.looked.connect(func(s: Side):
		if s == side:
			_look())
	z_index = -95
	world.paved.connect(queue_redraw)
	world.upgraded.connect(func(_s): queue_redraw())
	world.building_added.connect(func(_b): queue_redraw())
	world.building_removed.connect(func(_b, _s): queue_redraw())


static func tile(house: String, c: Vector2i) -> Texture2D:
	if posmod(hash(c), 13) == 0:           # a cracked one here and there
		return Art.texture("concrete/%s_cracked%d" % ["dark" if house == "k" else "tan", 1 + posmod(c.x + c.y, 3)])
	return Art.texture("concrete/%s_%d" % ["dark" if house == "k" else "tan", 1 + posmod(c.x * 5 + c.y * 7 + c.x * c.y * 3, COUNT)])


## A building that is still unfolding gets its shadow little by little.
func _process(_dt: float) -> void:
	if world.buildings.any(func(b): return b.age < BuildingView.RISE + 0.1):
		queue_redraw()


## With fog of war only slabs and buildings that were seen are drawn.
func _look() -> void:
	for c: Vector2i in world.concrete:
		if not _slabs.has(c) and (world.concrete[c] == side or world.sight.sees(side, c)):
			_slabs[c] = world.concrete[c]
	var now := _slabs.size() + 10000 * _standing().size()
	if now != _count:
		_count = now
		queue_redraw()


func _standing() -> Array:
	return world.buildings.filter(func(b): return b.side == side) + world.sight.enemy_buildings(side)


func _draw() -> void:
	if world.sight.on:
		_look()
	var concrete := _slabs if world.sight.on else world.concrete
	var standing := _standing()
	for c: Vector2i in concrete:
		var t := tile(concrete[c].house, c)
		draw_texture_rect(t, Rect2(Iso.center_on_screen(c) - t.get_size() / 4.0, t.get_size() / 2.0), false)
	for c: Vector2i in concrete:             # sand blown across, more of it at the edge
		var edge := SIDES.any(func(n): return not concrete.has(c + n))
		var pick := posmod(hash(c * 7 + Vector2i(3, 5)), 36)
		if pick % (4 if edge else 9) == 0:
			var t := Art.texture("sand/drift%d" % (1 + posmod(hash(c), 6)))
			draw_texture_rect(t, Rect2(Iso.center_on_screen(c) - t.get_size() / 4.0, t.get_size() / 2.0), false)
	for b: Building in standing:
		if not Catalog.paves(b.side.house):
			var t := Art.texture("sand/patch_%dx%d" % [b.def.foot.x, b.def.foot.y])
			draw_texture_rect(t, Rect2(Iso.to_screen(b.middle()) - t.get_size() / 4.0, t.get_size() / 2.0), false)
	for b: Building in standing:             # shadows fall on slabs and sand alike
		var title := Art.of(b)
		var art: Dictionary = Art.all().buildings[title]
		if art.get("shadow", false):
			var s := Art.texture("shadows/" + title)
			draw_texture_rect(s, Rect2(Iso.to_screen(Vector2(b.cell)) + Vector2(art.origin[0], art.origin[1]), s.get_size() * art.scale), false, Color(1, 1, 1, smoothstep(BuildingView.RISE * 0.25, BuildingView.RISE, b.age)))
