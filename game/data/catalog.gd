class_name Catalog
## Every building, unit and house in one place. Menus read names and prices only from here.
## The units differ from house to house. Their numbers, and how weapons work on armour, come from units.json,
## which is kept in step with the project's balance sheet.
## Prices and power follow Dune II, building health and the concrete rules follow the project's concrete spec,
## slab prices follow Dune 2000. The house names are those of Dune, as the
## project's owner asked; the art, the texts and the other names are Sunrift's own.

const HOUSES := {
	"i": {name = "Atreides", color = Color("a578e8"), motto = "Honour before gain", text = "Ivory halls, violet banners and soldiers who follow out of loyalty. They came to rule the desert well."},
	"k": {name = "Harkonnen", color = Color("e0503a"), motto = "Fear is cheaper than friendship", text = "Black iron and red furnaces. They take what the sand holds and leave nothing standing behind them."},
	"v": {name = "Ordos", color = Color("7fd44a"), motto = "Everything has a price", text = "Traders in grey steel and green light. They sell to every side and keep the best for themselves."},
	"t": {name = "Fremen", color = Color("3fb9b4"), motto = "The desert is our wall", text = "People of the deep desert. They build in the rock itself and need no concrete."},
}

## foot = footprint in tiles (down-right, down-left). power: above 0 is made, below 0 is used.
const BUILDINGS := {
	"yard": {name = "Construction Yard", text = "Puts up all other buildings.", cost = 0, time = 0.0, hp = 3000, power = 0, foot = Vector2i(3, 3), needs = []},
	"power": {name = "Power Plant", text = "Makes 100 power, less when damaged. Without power, work slows down and radar and rocket posts stop.", cost = 300, time = 9.0, hp = 800, power = 100, foot = Vector2i(2, 2), needs = ["yard"]},
	"refinery": {name = "Spice Refinery", text = "Turns spice into credits. Comes with one harvester.", cost = 400, time = 14.0, hp = 1600, power = -30, foot = Vector2i(3, 3), needs = ["power"], exit_rows = 1},
	"barracks": {name = "Barracks", text = "Trains soldiers.", cost = 300, time = 11.0, hp = 1100, power = -10, foot = Vector2i(2, 2), needs = ["power"]},
	"works": {name = "Vehicle Works", text = "Builds vehicles and harvesters.", cost = 600, time = 16.0, hp = 1800, power = -20, foot = Vector2i(3, 3), needs = ["refinery"], exit_rows = 1},
	"radar": {name = "Radar Post", text = "Shows the battle map while there is enough power.", cost = 400, time = 13.0, hp = 1100, power = -30, foot = Vector2i(2, 2), needs = ["refinery"]},
	"rocket_post": {name = "Rocket Post", text = "Fires rockets at enemies in range. Needs power.", cost = 250, time = 10.0, hp = 600, power = -25, foot = Vector2i(1, 1), needs = ["radar"], damage = 34, reload = 2.6, reach = 7.5, shot = "rocket"},
	"airfield": {name = "Airfield", text = "Builds aircraft. On its four pads they reload and are repaired.", cost = 500, time = 14.0, hp = 1500, power = -35, foot = Vector2i(3, 3), needs = ["works", "level2"]},
}

## Concrete. A building that is not fully on it starts damaged. Anyone but the desert house can lay it.
const SLABS := {
	"slab1": {name = "Concrete 1x1", short = "1x1", text = "Fills a gap or carries a Rocket Post.", cost = 5, time = 1.2, foot = Vector2i(1, 1), needs = ["yard"]},
	"slab2": {name = "Concrete 2x2", short = "2x2", text = "Buildings on full concrete start with full health. Without it they start with 80%.", cost = 20, time = 2.2, foot = Vector2i(2, 2), needs = ["yard"]},
	"slab3": {name = "Concrete 3x3", short = "3x3", text = "Paves nine tiles at once.", cost = 50, time = 3.4, foot = Vector2i(3, 3), needs = ["yard", "level2"]},
}
## Levels of the Construction Yard, after the plan the owner approved on 2026-12-31. The yard builds nothing else meanwhile.
const LEVELS := {
	"level2": {name = "Yard Level 2", short = "Level 2", text = "Opens the Airfield and siege units%s.", cost = 500, time = 20.0, level = 2, needs = ["yard", "radar"]},
	"level3": {name = "Yard Level 3", short = "Level 3", text = "Opens the special unit of your house.", cost = 1000, time = 45.0, level = 3, needs = ["yard", "level2", "works"]},
}
const NO_CONCRETE := ["t"]                   ## the Fremen build straight on rock at full health
const YARD_HP := {"t": 3200}

const BUILD_MENU := ["power", "refinery", "barracks", "works", "radar", "rocket_post", "airfield"]
const SLAB_MENU := ["slab1", "slab2", "slab3"]

const BARE_HEALTH := 0.8               ## share of health a building starts with on ground without concrete

const FULL_LOAD := 100.0
const CREDITS_PER_EMBER := 7
const FILL_PER_SECOND := 5.0
const UNLOAD_PER_SECOND := 16.0


static var _sheet := {}


static func sheet() -> Dictionary:
	if _sheet.is_empty():
		_sheet = JSON.parse_string(FileAccess.get_file_as_string("res://data/units.json"))
		for house: String in _sheet.houses:
			for kind: String in _sheet.houses[house]:
				_sheet.houses[house][kind].shot = _sheet.houses[house][kind].weapon
	return _sheet


## All units of a house in the order of the menu.
static func units(house: String) -> Dictionary:
	return sheet().houses[house]


## The vehicle that most of a house's army consists of, and the soldiers it starts with.
static func main_vehicle(house: String) -> String:
	return "tank" if units(house).has("tank") else "rocket_buggy"


## How much of a weapon's damage arrives. armor: foot, light, heavy or building.
static func effect(weapon: String, armor: String) -> float:
	return sheet().effect[weapon][armor]


## Units need the house, everything else is the same for all.
static func info(kind: String, house := "") -> Dictionary:
	return BUILDINGS[kind] if BUILDINGS.has(kind) else SLABS[kind] if SLABS.has(kind) else LEVELS[kind] if LEVELS.has(kind) else units(house)[kind]


## Work of the Construction Yard: buildings, concrete and its levels.
static func by_yard(kind: String) -> bool:
	return BUILDINGS.has(kind) or SLABS.has(kind) or LEVELS.has(kind)


static func flies(kind: String, house: String) -> bool:
	return units(house).has(kind) and units(house)[kind].from == "airfield"


static func text(kind: String, house: String) -> String:
	var t: String = info(kind, house).text
	return t % (" and 3x3 concrete" if paves(house) else "") if kind == "level2" else t


static func paves(house: String) -> bool:
	return not house in NO_CONCRETE


static func full_health(house: String, kind: String) -> float:
	return YARD_HP.get(house, BUILDINGS[kind].hp) if kind == "yard" else BUILDINGS[kind].hp


static func title(kind: String, house := "") -> String:
	return info(kind, house).name
