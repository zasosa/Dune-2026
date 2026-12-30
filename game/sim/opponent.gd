class_name Opponent
extends RefCounted
## The computer player. It follows the same rules, prices and placement limits as the human.

const PLAN := ["power", "refinery", "barracks", "power", "works", "refinery", "radar", "power", "rocket_post", "rocket_post", "power", "barracks", "rocket_post", "rocket_post"]
const LEVELS := {
	"easy": {title = "Easy", speed = 0.6, income = 0.8, first = 420.0, gap = 200.0, wave = 4, grow = 1},
	"normal": {title = "Normal", speed = 0.85, income = 1.0, first = 300.0, gap = 150.0, wave = 6, grow = 2},
	"hard": {title = "Hard", speed = 1.15, income = 1.3, first = 200.0, gap = 110.0, wave = 8, grow = 3},
}

var world: World
var side: Side
var level: Dictionary
var think := 0.0
var next_wave := 0.0
var wave := 0
var defend_at := Vector2.ZERO
var alarm := 0.0
var stuck_on := 0
var search := {}                       ## the hunt for a building site, spread over many moments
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
	if think > 0.0:
		return
	think = 1.0
	_build()
	_train()
	_fight()
	for b in world.buildings:
		if b.side == side and b.hp < b.max_hp() * 0.6 and side.credits > 500:
			b.repairing = true


func _count(kind: String) -> int:
	return world.buildings.filter(func(b): return b.side == side and b.kind == kind).size()


func _build() -> void:
	var line: Array = side.lines["yard"]
	if not line.is_empty():
		if line[0].ready:
			if search.is_empty():
				_search(line[0].kind)
			elif search.done:
				var at: Vector2i = search.found
				search = {}
				if at.x >= 0 and world.place(side, at):
					stuck_on = 0
				else:
					stuck_on += 1
					if stuck_on > 5:
						skip[line[0].kind] = world.time + 90.0
						world.cancel(side, line[0].kind)
						stuck_on = 0
		return
	if side.low_power() and world.missing(side, "power").is_empty() and skip.get("power", 0.0) < world.time:
		world.start(side, "power")
		return
	var want := {}
	for kind: String in PLAN:
		want[kind] = want.get(kind, 0) + 1
		if _count(kind) < want[kind] and skip.get(kind, 0.0) < world.time:
			if world.missing(side, kind).is_empty():
				world.start(side, kind)
			return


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
			if search.next >= search.tries.size() or search.good.size() >= 30:
				var front := Vector2(world.size, world.size) / 2.0
				if search.kind == "rocket_post":
					search.good.sort_custom(func(a, b): return Vector2(a).distance_to(front) < Vector2(b).distance_to(front))
				search.sorted = true
				search.next = 0
				return
			var c: Vector2i = search.tries[search.next]
			search.next += 1
			if world.why_not(search.kind, side, c, false) == "":
				search.good.append(c)
		return
	if search.next >= search.good.size():
		search.done = true
		return
	var site: Vector2i = search.good[search.next]
	search.next += 1
	if world.why_not(search.kind, side, site) == "":
		search.found = site
		search.done = true


func _train() -> void:
	var mine := world.units.filter(func(u): return u.side == side)
	var harvesters := mine.filter(func(u): return u.kind == "harvester").size() + side.count("harvester")
	if side.lines["works"].size() < 1:
		if harvesters < 2 * _count("refinery") and _count("refinery") > 0:
			world.start(side, "harvester")
		elif mine.size() < 34:
			world.start(side, ["tank", "tank", "buggy", "tank", "launcher"][world.rng.randi() % 5])
	if side.lines["barracks"].size() < 1 and mine.size() < 30 and side.credits > 250:
		world.start(side, ["rifleman", "rifleman", "rocketeer"][world.rng.randi() % 3])


func _fight() -> void:
	var idle: Array[Unit] = []
	var army := 0
	for u in world.units:
		if u.side == side and u.def.damage > 0:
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
