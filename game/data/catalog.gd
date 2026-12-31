class_name Catalog
## Every building, unit and house in one place. Menus read names and prices only from here.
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
	"barracks": {name = "Barracks", text = "Trains riflemen and rocket troopers.", cost = 300, time = 11.0, hp = 1100, power = -10, foot = Vector2i(2, 2), needs = ["power"]},
	"works": {name = "Vehicle Works", text = "Builds buggies, tanks, launchers and harvesters.", cost = 600, time = 16.0, hp = 1800, power = -20, foot = Vector2i(3, 3), needs = ["refinery"], exit_rows = 1},
	"radar": {name = "Radar Post", text = "Shows the battle map while there is enough power.", cost = 400, time = 13.0, hp = 1100, power = -30, foot = Vector2i(2, 2), needs = ["refinery"]},
	"rocket_post": {name = "Rocket Post", text = "Fires rockets at enemies in range. Needs power.", cost = 250, time = 10.0, hp = 600, power = -25, foot = Vector2i(1, 1), needs = ["radar"], damage = 34, reload = 2.6, reach = 7.5, shot = "rocket"},
}

## Concrete. A building that is not fully on it starts damaged. Anyone but the desert house can lay it.
const SLABS := {
	"slab1": {name = "Concrete 1x1", short = "1x1", text = "Fills a gap or carries a Rocket Post.", cost = 5, time = 1.2, foot = Vector2i(1, 1), needs = ["yard"]},
	"slab2": {name = "Concrete 2x2", short = "2x2", text = "Buildings on full concrete start with full health. Without it they start with 80%.", cost = 20, time = 2.2, foot = Vector2i(2, 2), needs = ["yard"]},
	"slab3": {name = "Concrete 3x3", short = "3x3", text = "Paves nine tiles at once.", cost = 50, time = 3.4, foot = Vector2i(3, 3), needs = ["yard", "upgrade"]},
	"upgrade": {name = "Yard Upgrade", short = "Upgrade", text = "Teaches the Construction Yard to lay 3x3 concrete.", cost = 400, time = 12.0, foot = Vector2i.ZERO, needs = ["yard"]},
}
const NO_CONCRETE := ["t"]                   ## the Fremen build straight on rock at full health
const YARD_HP := {"t": 3200}

const UNITS := {
	"rifleman": {name = "Rifleman", text = "Cheap soldier. Good against other soldiers.", cost = 60, time = 4.0, hp = 60, speed = 1.35, turn = 14.0, pull = 9.0, damage = 7, reload = 0.9, reach = 3.2, sight = 6.0, shot = "bullet", from = "barracks", needs = ["barracks"], foot = true, turret = false, brake = 12.0},
	"rocketeer": {name = "Rocket Trooper", text = "Slow soldier with a rocket tube. Good against vehicles.", cost = 100, time = 6.0, hp = 70, speed = 1.15, turn = 14.0, pull = 9.0, damage = 22, reload = 2.6, reach = 4.6, sight = 6.5, shot = "rocket", from = "barracks", needs = ["barracks"], foot = true, turret = false, brake = 12.0},
	"buggy": {name = "Raid Buggy", text = "Fast and light. Good for scouting and hunting soldiers.", cost = 150, time = 7.0, hp = 150, speed = 3.5, turn = 6.0, pull = 6.0, damage = 9, reload = 0.55, reach = 3.6, sight = 7.0, shot = "bullet", from = "works", needs = ["works"], foot = false, turret = false},
	"tank": {name = "Battle Tank", text = "The backbone of an army. Turns its gun while driving.", cost = 300, time = 11.0, hp = 320, speed = 2.0, turn = 3.6, damage = 32, reload = 1.9, reach = 4.6, sight = 6.5, shot = "shell", from = "works", needs = ["works"], foot = false, turret = true},
	"launcher": {name = "Rocket Launcher", text = "Long range against buildings. Weak up close.", cost = 450, time = 14.0, hp = 160, speed = 1.8, turn = 3.2, pull = 3.2, damage = 60, reload = 4.2, reach = 8.5, sight = 8.5, shot = "rocket", from = "works", needs = ["works", "radar"], foot = false, turret = true},
	"harvester": {name = "Harvester", text = "Gathers spice on its own. A full load is worth 700 credits.", cost = 300, time = 13.0, hp = 500, speed = 2.4, turn = 2.8, pull = 3.2, damage = 0, reload = 0.0, reach = 0.0, sight = 0.0, shot = "", from = "works", needs = ["works", "refinery"], foot = false, turret = false},
}

const BUILD_MENU := ["power", "refinery", "barracks", "works", "radar", "rocket_post"]
const SLAB_MENU := ["slab1", "slab2", "slab3", "upgrade"]
const UNIT_MENU := ["rifleman", "rocketeer", "buggy", "tank", "launcher", "harvester"]

## How much of the damage arrives: soldiers, vehicles, buildings.
const BARE_HEALTH := 0.8               ## share of health a building starts with on ground without concrete
const EFFECT := {"bullet": [1.0, 0.5, 0.25], "shell": [0.45, 1.0, 0.9], "rocket": [0.5, 1.1, 1.0]}

const FULL_LOAD := 100.0
const CREDITS_PER_EMBER := 7
const FILL_PER_SECOND := 5.0
const UNLOAD_PER_SECOND := 16.0


static func info(kind: String) -> Dictionary:
	return BUILDINGS[kind] if BUILDINGS.has(kind) else (SLABS[kind] if SLABS.has(kind) else UNITS[kind])


## Work of the Construction Yard: buildings, concrete and its upgrade.
static func by_yard(kind: String) -> bool:
	return BUILDINGS.has(kind) or SLABS.has(kind)


static func paves(house: String) -> bool:
	return not house in NO_CONCRETE


static func full_health(house: String, kind: String) -> float:
	return YARD_HP.get(house, BUILDINGS[kind].hp) if kind == "yard" else BUILDINGS[kind].hp


static func title(kind: String) -> String:
	return info(kind).name
