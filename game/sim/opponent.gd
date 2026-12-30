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
	if think > 0.0 or world.over:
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
			var at := _find_place(line[0].kind)
			if at.x >= 0:
				world.place(side, at)
				stuck_on = 0
			else:
				stuck_on += 1
				if stuck_on > 8:
					world.cancel(side, line[0].kind)
					stuck_on = 0
		return
	if side.low_power() and world.missing(side, "power").is_empty():
		world.start(side, "power")
		return
	var want := {}
	for kind: String in PLAN:
		want[kind] = want.get(kind, 0) + 1
		if _count(kind) < want[kind]:
			if world.missing(side, kind).is_empty():
				world.start(side, kind)
			return


func _find_place(kind: String) -> Vector2i:
	var home := world.buildings.filter(func(b): return b.side == side)
	if home.is_empty():
		return Vector2i(-1, -1)
	var from: Vector2i = home[world.rng.randi() % home.size()].cell if stuck_on > 2 else home[0].cell
	@warning_ignore("integer_division")
	var front := Vector2(world.size, world.size) / 2.0
	var tries: Array[Vector2i] = []
	for r in range(1, 17):
		tries.append_array(World.ring(from, r))
	var good: Array[Vector2i] = []
	for c in tries:
		if world.why_not(kind, side, c, false) == "":
			good.append(c)
			if good.size() >= 30:
				break
	if kind == "rocket_post":
		good.sort_custom(func(a, b): return Vector2(a).distance_to(front) < Vector2(b).distance_to(front))
	for c in good:
		if world.why_not(kind, side, c) == "":
			return c
	return Vector2i(-1, -1)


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
	var foe := world.enemy_of(side)
	var home := Vector2(side_home())
	var best := Vector2i(-1, -1)
	var best_d := INF
	for b in world.buildings:
		if b.side == foe:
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
