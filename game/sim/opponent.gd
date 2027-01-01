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
var scout: Unit                        ## fog of war: whoever looks for the enemy
var scout_wait := 0.0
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
		if who == side and _ours(where):
			defend_at = where
			alarm = 6.0)


## Worth calling the army for: near our buildings, or a harvester. A scout in trouble far away is not,
## otherwise two close neighbours are at war as soon as one looks at the other.
func _ours(where: Vector2) -> bool:
	for b in world.buildings:
		if b.side == side and b.middle().distance_to(where) < 13.0:
			return true
	for u in world.units:
		if u.side == side and u.kind == "harvester" and u.middle().distance_to(where) < 1.0:
			return true
	return false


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
	_lead()
	_look_for_enemies()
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
	var fields := world.buildings.filter(func(b): return b.side != side and b.kind == "airfield" and world.sight.knows(side, b)).size()
	if world.sight.on:
		return fields * 2 + world.sight.air_seen.get(side, {}).keys().filter(func(a): return a.alive).size()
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
	var hero := Heroes.hero_of(side.house)
	if side.level >= 3 and side.lines["barracks"].size() < 1 and side.credits > 1100 and mine.size() >= 6 and world.start(side, hero):
		return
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
			if o.side != side and o.kind == "harvester" and o.job in ["go", "fill"] and world.on_sand(o.cell) and world.seen(o, side) and (prey == null or o.pos.distance_to(u.pos) < prey.pos.distance_to(u.pos)):
				prey = o
		if prey == null:
			if world.sight.on and u.parked():      # waits where their harvesters should come
				var field := _their_field()
				if field.x >= 0 and u.pos.distance_to(Iso.center(field)) > 4.0:
					world.order_move([u] as Array[Unit], field)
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
		if u.side == side and u.armed() and not u.def.traits.get("power", "") == "disguise":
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
		if world.sight.on and world.sight.enemy_buildings(side).is_empty():      # only a guess: soon the next one
			next_wave = world.time + minf(level.gap, 60.0)


## The hero: uses the power, walks home when badly hurt. On the hardest level its army leaves a worm's circle.
func _lead() -> void:
	var u := world.heroes.living(side)
	if u and u.side == side:
		if world.heroes.power_of(u) == "disguise":
			HeroBrain.sneak(world, u, side_home() + Vector2i(1, 5))
		else:
			if u.hp < u.max_hp() * 0.35 and u.quiet < 3.0 and u.order != Unit.Order.MOVE and u.leap.is_empty() and Vector2(u.cell - side_home()).length() > 10.0:
				world.order_move([u] as Array[Unit], side_home() + Vector2i(1, 5))
			HeroBrain.think(world, u)
	if level.first > 200.0:
		return
	for w in world.heroes.calls:
		if w.state != Worm.State.CALLED or w.caller == side:
			continue
		for o in world.units.duplicate():
			if o.side == side and not o.carried and not o.moving() and o.pos.distance_to(w.pos) < w.wide + 0.5:
				if o.kind == "harvester":
					world.to_rock(o)
				else:
					var out: Vector2 = (o.pos - w.pos + Vector2(0.01, 0.0)).normalized() * 4.0
					world.order_move([o] as Array[Unit], Vector2i((w.pos + out).floor()), o.order == Unit.Order.HUNT)


func _target() -> Vector2i:
	var home := Vector2(side_home())
	var best := Vector2i(-1, -1)
	var best_d := INF
	for b: Building in world.sight.enemy_buildings(side):
		if b.side != side:
			var d := b.middle().distance_to(home) * world.rng.randf_range(0.8, 1.2)
			if d < best_d:
				best_d = d
				best = Vector2i(b.middle().floor())
	return best if best.x >= 0 or not world.sight.on else _unexplored()


## Fog of war: the nearest start place nobody of ours has looked at yet, after that any corner of the map.
func _unexplored() -> Vector2i:
	var home := Vector2(side_home())
	var best := Vector2i(-1, -1)
	var best_d := INF
	for p: Array in world.map.start:
		var c := Vector2i(int(p[0]), int(p[1])) + Vector2i.ONE
		var d := Vector2(c).distance_to(home)
		if not world.sight.uncovered(side, c) and d < best_d:
			best = c
			best_d = d
	if best.x >= 0:
		return best
	for i in 60:
		var c := Vector2i(world.rng.randi_range(4, world.size - 5), world.rng.randi_range(4, world.size - 5))
		if world.terrain[c.y][c.x] in ["r", "s"] and not world.sight.uncovered(side, c):
			return c
	for i in 20:                           # all seen once: go round again
		var c := Vector2i(world.rng.randi_range(4, world.size - 5), world.rng.randi_range(4, world.size - 5))
		if world.terrain[c.y][c.x] in ["r", "s"] and not world.sight.sees(side, c):
			return c
	return Vector2i(-1, -1)


## Fog of war: one fast unit looks for the enemy until a building of theirs is known.
func _look_for_enemies() -> void:
	if not world.sight.on or world.time < 45.0:
		return
	if scout and (not scout.alive or scout.side != side):
		scout = null
		scout_wait = world.time + 40.0
	if not world.sight.enemy_buildings(side).is_empty():
		if scout:
			world.order_move([scout] as Array[Unit], side_home() + Vector2i(1, 5))
			scout = null
		return
	if scout == null:
		if world.time < scout_wait:
			return
		for u in world.units:
			if u.side == side and u.armed() and u.order == Unit.Order.IDLE and not Heroes.is_hero(u) and (scout == null or u.def.speed > scout.def.speed):
				scout = u
	if scout and scout.hp < scout.max_hp() * 0.5 and scout.quiet < 2.0:      # not a fight for one alone
		world.order_move([scout] as Array[Unit], side_home() + Vector2i(1, 5))
		scout = null
		scout_wait = world.time + 40.0
		return
	if scout and scout.parked():
		var to := _unexplored()
		if to.x >= 0:
			world.order_move([scout] as Array[Unit], to)


## Spice next to a refinery of the enemy that we know of.
func _their_field() -> Vector2i:
	for b: Building in world.sight.enemy_buildings(side):
		if b.kind == "refinery":
			for r in range(1, 18):
				for c in World.ring(b.cell, r):
					if world.ember.get(c, 0.0) > 0.0 and world.sight.uncovered(side, c):
						return c
	return Vector2i(-1, -1)


func side_home() -> Vector2i:
	for b in world.buildings:
		if b.side == side:
			return b.cell
	return Vector2i.ZERO
