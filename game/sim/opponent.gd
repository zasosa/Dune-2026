class_name Opponent
extends RefCounted
## The computer player. It follows the same rules, prices and placement limits as the human.

const PLAN := ["power", "refinery", "barracks", "power", "works", "refinery", "radar", "power", "rocket_post", "level2", "rocket_post", "power", "barracks", "level3", "rocket_post", "rocket_post"]
## What each house orders, drawn at random; a kind named twice comes twice as often.
const VEHICLES := {
	"i": ["tank", "tank", "tank", "buggy", "launcher", "sonic_tank"],
	"k": ["tank", "tank", "tank", "buggy", "launcher", "devastator"],
	"v": ["tank", "tank", "tank", "buggy", "deviator"],
	"t": ["rocket_buggy", "rocket_buggy", "rocket_buggy", "buggy", "sand_crawler"],
}
const SOLDIERS := {
	"i": ["rifleman", "rifleman", "rocketeer"],
	"k": ["rifleman", "rifleman", "rocketeer"],
	"v": ["rifleman", "rifleman", "rocketeer", "rifleman", "rocketeer", "saboteur"],
	"t": ["rifleman", "rifleman", "fedaykin", "rifleman", "fedaykin", "thumper"],
}
## What shoots at aircraft, ordered more often once an enemy flies.
const AGAINST_AIR := {
	"i": ["rocketeer"],
	"k": ["rocketeer"],
	"v": ["rocketeer"],
	"t": ["fedaykin", "rocket_buggy"],
}
const LEVELS := {
	"easy": {title = "Easy", speed = 0.6, income = 0.8, wary = false, first = 420.0, gap = 200.0, wave = 4, grow = 1},
	"normal": {title = "Normal", speed = 0.85, income = 1.0, wary = true, first = 300.0, gap = 150.0, wave = 6, grow = 2},
	"hard": {title = "Hard", speed = 1.15, income = 1.3, wary = true, first = 200.0, gap = 110.0, wave = 8, grow = 3},
}

var world: World
var side: Side
var level: Dictionary
var think := 0.0
var yard_think := 0.0
var next_wave := 0.0
var wave := 0
var defend_at := Vector2.ZERO
var alarm := 0.0
var stuck_on := 0
var search := {}                       ## the hunt for a building site, spread over many moments
var site := {}                         ## {kind, cell, laid}: chosen place that is being paved
var slab_at := Vector2i(-1, -1)
var failed := {}                       ## kind: how often no place was found
var skip := {}                         ## kind: time until which it is not tried again for lack of room


func setup(w: World, s: Side, level_name: String) -> void:
	world = w
	side = s
	level = LEVELS[level_name]
	side.speed = level.speed
	side.income = level.income
	next_wave = level.first
	wave = level.wave
	w.under_attack.connect(func(who: Side, where: Vector2):
		if who == side:
			defend_at = where
			alarm = 6.0)


func step(dt: float) -> void:
	alarm -= dt
	think -= dt
	if world.over:
		return
	if not search.is_empty() and not search.done:
		_search_on()
	yard_think -= dt
	if yard_think <= 0.0:                # the yard has many small jobs when it paves, so it is looked after more often
		yard_think = 0.25
		_build()
	if think > 0.0:
		return
	think = 1.0
	if level.wary:
		for w in world.worms:
			if w.state == Worm.State.HUNT and w.prey.side == side and w.prey.alive and w.prey.kind == "harvester" and w.prey.job != "flee":
				world.to_rock(w.prey)
	_train()
	_fight()
	_thump()
	for b in world.buildings:
		if b.side == side and b.hp < b.max_hp() * 0.6 and side.credits > 500:
			b.repairing = true


func _count(kind: String) -> int:
	if Catalog.LEVELS.has(kind):
		return int(side.level >= Catalog.LEVELS[kind].level)
	return world.buildings.filter(func(b): return b.side == side and b.kind == kind).size()


func _build() -> void:
	var line: Array = side.lines["yard"]
	if not line.is_empty():
		if line[0].ready:
			if Catalog.SLABS.has(line[0].kind):
				if not world.place(side, slab_at):
					world.cancel(side, line[0].kind)
			elif site.get("kind", "") == line[0].kind:
				if world.place(side, site.cell):
					site = {}
				elif world.why_not(line[0].kind, side, site.cell) != "Units are in the way" or world.time > site.until:
					site = {}
				elif world.time > site.get("asked", 0.0):
					site.asked = world.time + 3.0
					world.clear_site(side, line[0].kind, site.cell)
			elif search.is_empty():
				_search(line[0].kind)
			elif search.done:
				var at: Vector2i = search.found
				search = {}
				if at.x >= 0 and world.place(side, at):
					stuck_on = 0
				else:
					stuck_on += 1
					if stuck_on > 5:
						_give_up(line[0].kind)
						world.cancel(side, line[0].kind)
						stuck_on = 0
		return
	if side.low_power() and world.missing(side, "power").is_empty() and skip.get("power", 0.0) < world.time:
		_begin("power")
		return
	if not site.is_empty():               # finish what is begun, also when an earlier building may be tried again
		if world.time < site.until and world.missing(side, site.kind).is_empty():
			_begin(site.kind)
			return
		_give_up(site.kind)
	var want := {}
	for kind: String in PLAN:
		want[kind] = want.get(kind, 0) + 1
		if _count(kind) < want[kind] and skip.get(kind, 0.0) < world.time:
			if world.missing(side, kind).is_empty():
				_begin(kind)
			return
	if _count("rocket_post") < mini(4 + _air_threat(), 8) and skip.get("rocket_post", 0.0) < world.time and world.missing(side, "rocket_post").is_empty():
		_begin("rocket_post" if side.made - side.used >= 25 else "power")


## Two for each enemy airfield and one for each armed aircraft.
func _air_threat() -> int:
	var fields := world.buildings.filter(func(b): return b.side != side and b.kind == "airfield").size()
	return 0 if fields == 0 and world.air.is_empty() else fields * 2 + world.air.filter(func(a): return a.side != side and a.armed()).size()


## No room for this kind: the plan goes on without it, and each further try waits longer.
func _give_up(kind: String) -> void:
	failed[kind] = failed.get(kind, 0) + 1
	side.roomy = true
	skip[kind] = world.time + minf(45.0 * failed[kind], 240.0)
	if site.get("kind", "") == kind:
		site = {}


## Houses that pave choose the place first, lay concrete there and only then start the building.
func _begin(kind: String) -> void:
	if not Catalog.paves(side.house) or Catalog.LEVELS.has(kind):
		world.start(side, kind)
		return
	if site.get("kind", "") != kind:
		if search.is_empty() or search.kind != kind:
			_search(kind)
		elif search.done:
			var at: Vector2i = search.found
			search = {}
			if at.x >= 0:
				stuck_on = 0
				site = {kind = kind, cell = at, laid = 0, until = world.time + 120.0}
			else:
				stuck_on += 1
				if stuck_on > 5:
					_give_up(kind)
					stuck_on = 0
		return
	if site.laid < 9:
		var next := _next_slab(kind, site.cell)
		if next.x >= 0:
			slab_at = next
			site.laid += 1
			world.start(side, "slab1" if kind == "rocket_post" and World.core_of(kind, site.cell).has_point(next) else "slab2")
			return
	world.start(side, kind)
	site.until = world.time + 45.0


## The slab that covers most of the site, or else one that brings the concrete closer to it.
func _next_slab(kind: String, cell: Vector2i) -> Vector2i:
	var core := World.core_of(kind, cell)
	var open := World.tiles_of(core).filter(func(c): return world.concrete.get(c) != side)
	if open.is_empty():
		return Vector2i(-1, -1)
	if kind == "rocket_post" and world.why_not("slab1", side, cell) == "":
		return cell
	var best := Vector2i(-1, -1)
	var best_score := -INF
	for c in World.tiles_of(core.grow(7)):
		var covers := open.filter(func(o): return Rect2i(c, Vector2i(2, 2)).has_point(o)).size()
		var score := covers * 100.0 - (Vector2(c) + Vector2.ONE).distance_to(core.get_center())
		if score > best_score and world.why_not("slab2", side, c) == "":
			best = c
			best_score = score
	return best


## Finds a building site at once. During a battle the same search runs in small portions instead.
func _find_place(kind: String) -> Vector2i:
	_search(kind)
	while not search.done:
		_search_on()
	var at: Vector2i = search.found
	search = {}
	return at


func _search(kind: String) -> void:
	search = {kind = kind, tries = [] as Array[Vector2i], good = [] as Array[Vector2i], next = 0, sorted = false, done = false, found = Vector2i(-1, -1)}
	var home := world.buildings.filter(func(b): return b.side == side)
	if home.is_empty():
		search.done = true
		return
	var from: Vector2i = home[world.rng.randi() % home.size()].cell if stuck_on > 2 else home[0].cell
	for r in range(1, 17):
		search.tries.append_array(World.ring(from, r))


## One portion: forty quick looks, or one thorough check.
func _search_on() -> void:
	if not search.sorted:
		for i in 40:
			if search.next >= search.tries.size() or search.good.size() >= 30 + stuck_on * 40:      # looks further out after each failure
				var front := Vector2(world.size, world.size) / 2.0
				if search.kind == "rocket_post":
					search.good.sort_custom(func(a, b): return Vector2(a).distance_to(front) < Vector2(b).distance_to(front))
				search.sorted = true
				search.next = 0
				return
			var c: Vector2i = search.tries[search.next]
			search.next += 1
			if world.why_not(search.kind, side, c, false, false) == "":
				search.good.append(c)
		return
	if search.next >= search.good.size():
		search.done = true
		return
	var at: Vector2i = search.good[search.next]
	search.next += 1
	if world.why_not(search.kind, side, at, true, false) == "":
		search.found = at
		search.done = true


func _train() -> void:
	var mine := world.units.filter(func(u): return u.side == side)
	var harvesters := mine.filter(func(u): return u.kind == "harvester").size() + side.count("harvester")
	# with a few defenders at home, a building that still costs money comes before more soldiers
	var saving: bool = mine.size() >= 8 and alarm <= 0.0 and not side.lines["yard"].is_empty() and not side.lines["yard"][0].ready and side.credits < 400.0
	if side.lines["works"].size() < 1:
		if harvesters < 2 * _count("refinery") and _count("refinery") > 0:
			world.start(side, "harvester")
		elif mine.size() < 34 and not saving:
			world.start(side, _pick(VEHICLES))
	if side.lines["barracks"].size() < 1 and mine.size() < 30 and side.credits > 250 and not saving:
		var kind := _pick(SOLDIERS)
		if kind != "thumper" or (level.wary and side.count(kind) == 0 and not mine.any(func(u): return u.kind == kind)):
			world.start(side, kind)


func _pick(from: Dictionary) -> String:
	var list: Array = from[side.house]
	if _air_threat() > 0 and world.rng.randf() < 0.4:
		for kind: String in AGAINST_AIR[side.house]:
			if kind in list:
				return kind
	return list[world.rng.randi() % list.size()]


## Carries a thumper to where an enemy harvester works and plants it there.
func _thump() -> void:
	for u: Unit in world.units.filter(func(u): return u.side == side and u.def.traits.has("calls_worm") and u.planted <= 0.0):
		var prey: Unit = null
		for o in world.units:
			if o.side != side and o.kind == "harvester" and o.job in ["go", "fill"] and world.on_sand(o.cell) and (prey == null or o.pos.distance_to(u.pos) < prey.pos.distance_to(u.pos)):
				prey = o
		if prey == null:
			continue
		if prey.pos.distance_to(u.pos) < 4.0:
			if not u.parked():
				world.order_stop([u] as Array[Unit])
			elif world.plant(u) != "":            # rock underfoot, or another one beats: a little further on
				world.order_move([u] as Array[Unit], prey.cell)
		elif u.parked() or Vector2(u.goal).distance_to(prey.pos) > 6.0:
			world.order_move([u] as Array[Unit], prey.cell)


func _fight() -> void:
	var idle: Array[Unit] = []
	var army := 0
	for u in world.units:
		if u.side == side and u.armed():
			army += 1
			if u.order == Unit.Order.IDLE:
				idle.append(u)
	if alarm > 0.0 and not idle.is_empty():
		world.order_move(idle, Vector2i(defend_at.floor()), true)
		alarm = 0.0
		return
	if world.time < next_wave or idle.size() < mini(wave, 20):
		return
	next_wave = world.time + level.gap
	wave += level.grow
	var goal := _target()
	if goal.x >= 0:
		world.order_move(idle, goal, true)


func _target() -> Vector2i:
	var home := Vector2(side_home())
	var best := Vector2i(-1, -1)
	var best_d := INF
	for b in world.buildings:
		if b.side != side:
			var d := b.middle().distance_to(home) * world.rng.randf_range(0.8, 1.2)
			if d < best_d:
				best_d = d
				best = Vector2i(b.middle().floor())
	return best


func side_home() -> Vector2i:
	for b in world.buildings:
		if b.side == side:
			return b.cell
	return Vector2i.ZERO
