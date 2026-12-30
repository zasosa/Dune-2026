class_name Nav
extends RefCounted
## Finds ways for one kind of unit. A tile is open only if the unit's whole picture stays clear of every
## building picture there, so nothing is ever driven behind or in front of a building it would cover.

var kind := ""
var box := Rect2()
var size := 0
var grid := AStarGrid2D.new()
var closed := PackedInt32Array()      ## how many things close each tile


func setup(unit_kind: String, map_size: int, terrain: PackedStringArray) -> void:
	kind = unit_kind
	box = Art.unit_box(kind)
	size = map_size
	closed.resize(size * size)
	grid.region = Rect2i(0, 0, size, size)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for y in size:
		for x in size:
			var c := Vector2i(x, y)
			if terrain[y][x] == "c" or x == 0 or y == 0 or x == size - 1 or y == size - 1:
				close([c])
			elif terrain[y][x] == "s":
				grid.set_point_weight_scale(c, 1.25)


func inside(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size


func open(c: Vector2i) -> bool:
	return inside(c) and closed[c.y * size + c.x] == 0


func close(cells: Array) -> void:
	for c: Vector2i in cells:
		closed[c.y * size + c.x] += 1
		grid.set_point_solid(c, true)


func reopen(cells: Array) -> void:
	for c: Vector2i in cells:
		closed[c.y * size + c.x] -= 1
		if closed[c.y * size + c.x] == 0:
			grid.set_point_solid(c, false)


func box_at(c: Vector2i) -> Rect2:
	return Rect2(box.position + Iso.center_on_screen(c), box.size)


## Tiles where this unit would touch any of the given screen strips.
func tiles_touching(strips: Array[Rect2], bounds: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var area := Rect2(bounds.position - box.end, bounds.size + box.size)
	for c in tiles_in(area):
		var b := box_at(c)
		if not b.intersects(bounds):
			continue
		for s in strips:
			if b.intersects(s):
				found.append(c)
				break
	return found


## All tiles whose centre lies in a screen rectangle.
func tiles_in(area: Rect2) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	for row in range(int(floor(area.position.y / 32.0)), int(ceil(area.end.y / 32.0)) + 1):
		for col in range(int(floor(area.position.x / 64.0)), int(ceil(area.end.x / 64.0)) + 1):
			# centre of tile (x, y) is at column x - y and row x + y + 1
			var sum := row - 1
			if (sum + col) % 2 != 0:
				continue
			@warning_ignore("integer_division")
			var c := Vector2i((sum + col) / 2, (sum - col) / 2)
			if inside(c):
				found.append(c)
	return found


func path(from: Vector2i, to: Vector2i, avoid: Array[Vector2i] = []) -> Array[Vector2i]:
	var added: Array[Vector2i] = []
	for c in avoid:
		if c != from and not grid.is_point_solid(c):
			grid.set_point_solid(c, true)
			added.append(c)
	var p := grid.get_id_path(from, to, true)
	for c in added:
		grid.set_point_solid(c, false)
	if not p.is_empty():
		p.remove_at(0)
	return p


func connected(from: Vector2i, to: Vector2i) -> bool:
	return open(from) and open(to) and not grid.get_id_path(from, to).is_empty()
