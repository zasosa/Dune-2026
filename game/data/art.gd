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
	return all().units[unit_key(house, kind)]


## Soldiers that lend heroes their pictures until those are painted.
const UNIT_STAND_IN := {"muaddib": "fedaykin", "feyd": "rocketeer", "duncan": "rifleman", "dancer": "saboteur"}


static func unit_key(house: String, kind: String) -> String:
	if not all().units.has("%s_%s" % [house, kind]) and UNIT_STAND_IN.has(kind):
		kind = UNIT_STAND_IN[kind]
	return "%s_%s" % [house, kind]


static func building(house: String, kind: String) -> Dictionary:
	return all().buildings[key(house, kind)]


## Pictures that are not painted yet borrow another one.
const STAND_IN := {"yard2": "yard", "yard3": "yard2", "airfield": "works"}


static func key(house: String, kind: String) -> String:
	while not all().buildings.has("%s_%s" % [house, kind]) and STAND_IN.has(kind):
		kind = STAND_IN[kind]
	return "%s_%s" % [house, kind]


## Name of a building's pictures. A yard looks different on each level.
static func of(b: Building) -> String:
	return key(b.side.house, "yard%d" % b.side.level if b.kind == "yard" and b.side.level > 1 else b.kind)


static func aircraft(house: String, kind: String) -> Dictionary:
	return all().get("aircraft", {}).get("%s_%s" % [house, kind], {})


## The four spots on an airfield's roof, in pixels from the middle of its footprint.
static func pads(house: String) -> Array[Vector2]:
	var list: Array[Vector2] = []
	for p: Array in building(house, "airfield").get("pads", [[0, -34], [-68, 0], [68, 0], [0, 34]]):
		list.append(Vector2(p[0], p[1]))
	return list


static func solid(house: String, kind: String, cell: Vector2i) -> Rect2i:
	return Rect2i(cell, Catalog.BUILDINGS[kind].foot - Vector2i(0, int(building(house, kind).get("free_rows", 0))))


static func texture(path: String) -> Texture2D:
	if not _textures.has(path):
		_textures[path] = load("res://art/%s.png" % path)
	return _textures[path]


static func icon(house: String, kind: String) -> Texture2D:
	var path := "icons/%s_%s" % [house, {"level2": "yard2", "level3": "yard3"}.get(kind, kind)]
	if not ResourceLoader.exists("res://art/%s.png" % path):
		path = "icons/%s_%s" % [house, {"level2": "yard", "level3": "yard", "airfield": "works"}.get(kind, "harvester")]
	return texture(path)


## Picture on the button of a hero's power; the hero's own until there is one.
static func power_icon(house: String, kind: String) -> Texture2D:
	var path := "icons/%s_%s_power" % [house, kind]
	return texture(path) if ResourceLoader.exists("res://art/%s.png" % path) else icon(house, kind)


## Screen box a unit can fill in any facing, relative to the point it stands on. The same for all houses.
static func unit_box(kind: String) -> Rect2:
	if not _boxes.has(kind):
		var box := Rect2()
		for house: String in Catalog.HOUSES:
			if not Catalog.units(house).has(kind):
				continue
			if Catalog.flies(kind, house):
				var a: Array = aircraft(house, kind).get("box", [-46, -34, 92, 56])
				return Rect2(a[0], a[1], a[2], a[3])
			var b: Array = unit(house, kind).box
			var r := Rect2(b[0], b[1], b[2], b[3])
			box = r if box.size == Vector2.ZERO else box.merge(r)
		_boxes[kind] = box
	return _boxes[kind]


## Horizontal strips covering the building's picture, relative to the top corner of its footprint.
static func outline(house: String, kind: String) -> Array[Rect2]:
	var name := house + kind
	if not _outlines.has(name):
		var d := building(house, "yard3" if kind == "yard" else kind)      # room for all its levels from the start
		var strips: Array[Rect2] = []
		var c: float = d.cell
		for y in d.mask.size():
			var row: String = d.mask[y]
			var from := row.find("#")
			if from >= 0:
				strips.append(Rect2(d.origin[0] + from * c, d.origin[1] + y * c, (row.rfind("#") - from + 1) * c, c))
		_outlines[name] = strips
	return _outlines[name]


static func bounds(strips: Array[Rect2]) -> Rect2:
	var b := strips[0]
	for s in strips:
		b = b.merge(s)
	return b
