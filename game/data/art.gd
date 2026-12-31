class_name Art
## Sizes and outlines of the pictures, measured by tools/make_assets.py. The rules use them so that no
## picture ever covers another one.

static var data: Dictionary = {}
static var _boxes: Dictionary = {}
static var _outlines: Dictionary = {}
static var _textures: Dictionary = {}


static func all() -> Dictionary:
	if data.is_empty():
		data = JSON.parse_string(FileAccess.get_file_as_string("res://data/art.json"))
	return data


static func unit(house: String, kind: String) -> Dictionary:
	return all().units[unit_file(house, kind)]


## Pictures that are not drawn yet are lent by a similar unit.
const STAND_IN := {"sonic_tank": "tank", "devastator": "tank", "deviator": "launcher", "saboteur": "rifleman", "fedaykin": "rocketeer", "rocket_buggy": "buggy", "sand_crawler": "launcher", "thumper": "rifleman"}


static func unit_file(house: String, kind: String) -> String:
	var own := "%s_%s" % [house, kind]
	return own if all().units.has(own) else "%s_%s" % [house, STAND_IN[kind]]


static func building(house: String, kind: String) -> Dictionary:
	return all().buildings["%s_%s" % [house, kind]]


static func solid(house: String, kind: String, cell: Vector2i) -> Rect2i:
	return Rect2i(cell, Catalog.BUILDINGS[kind].foot - Vector2i(0, int(building(house, kind).get("free_rows", 0))))


static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load("res://art/%s.png" % path)
	return _textures[path]


static func icon(house: String, kind: String) -> Texture2D:
	return texture("icons/%s" % (unit_file(house, kind) if Catalog.is_unit(kind) else "%s_%s" % [house, kind]))


## Screen box a unit can fill in any facing, relative to the point it stands on. The same for all houses.
static func unit_box(kind: String) -> Rect2:
	if not _boxes.has(kind):
		var box := Rect2()
		for house: String in Catalog.HOUSES:
			if not Catalog.units(house).has(kind):
				continue
			var b: Array = unit(house, kind).box
			var r := Rect2(b[0], b[1], b[2], b[3])
			box = r if box.size == Vector2.ZERO else box.merge(r)
		_boxes[kind] = box
	return _boxes[kind]


## Horizontal strips covering the building's picture, relative to the top corner of its footprint.
static func outline(house: String, kind: String) -> Array[Rect2]:
	var key := house + kind
	if not _outlines.has(key):
		var d := building(house, kind)
		var strips: Array[Rect2] = []
		var c: float = d.cell
		for y in d.mask.size():
			var row: String = d.mask[y]
			var from := row.find("#")
			if from >= 0:
				strips.append(Rect2(d.origin[0] + from * c, d.origin[1] + y * c, (row.rfind("#") - from + 1) * c, c))
		_outlines[key] = strips
	return _outlines[key]


static func bounds(strips: Array[Rect2]) -> Rect2:
	var b := strips[0]
	for s in strips:
		b = b.merge(s)
	return b
