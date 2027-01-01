class_name Worm
extends RefCounted
## A sandworm. It lives under open sand, hears what drives there and swallows it. Rock and concrete are safe.

enum State { AWAY, ROAM, HUNT, STRIKE, CALLED }

const ROAM_SPEED := 1.5
const HUNT_SPEED := 2.5                ## faster than tanks and harvesters on sand, slower than buggies
const BITE := 0.8                      ## seconds from breaking the surface to closing the mouth
const STRIKE := 1.9
const REACH := 0.95

var world: World
var state := State.AWAY
var pos := Vector2.ZERO
var heading := 0.0
var clock := 0.0                       ## seconds left in AWAY, seconds gone in STRIKE
var prey: Unit
var path: Array[Vector2i] = []
var eaten := 0
var bait: Unit                         ## the thumper it follows
var caller: Side                       ## who chose the spot where it comes up
var spares := false                    ## leaves the caller's side alone
var wide := REACH
var _listen := 0.0
var _warned := {}


func setup(w: World, first: float) -> void:
	world = w
	clock = first


func visible() -> bool:
	return state != State.AWAY


func step(dt: float) -> void:
	match state:
		State.CALLED:
			clock -= dt
			if clock <= 0.0:
				state = State.STRIKE
				clock = 0.0
				world.worm_strikes.emit(self)
		State.AWAY:
			clock -= dt
			if clock <= 0.0:
				_appear()
		State.ROAM:
			_go(ROAM_SPEED * dt)
			if path.is_empty():
				_wander()
			_listen -= dt
			if _listen <= 0.0:
				_listen = 0.5
				_look_for_prey()
			clock -= dt
			if clock <= 0.0:
				_leave()
		State.HUNT:
			_hunt(dt)
		State.STRIKE:
			var before := clock
			clock += dt
			if prey and prey.alive and not prey.carried and clock < BITE:
				pos = pos.move_toward(prey.pos, 1.5 * dt)
			if before < BITE and clock >= BITE:
				_bite()
			if clock >= STRIKE:
				_leave()


## How far away the worm hears a unit, in tiles. 0 for everything that is not on sand.
func hears(u: Unit) -> float:
	if u.carried or not world.on_sand(u.cell) or world.heroes.worm_spares(u):
		return 0.0
	if u.shield > 0.0:
		return u.def.traits.worm_hears_from
	if u.planted > 0.0:
		return u.def.traits.hears_from
	if u.def.foot:
		return 5.0 if u.moving() else 2.0
	return 14.0 if u.moving() or u.job == "fill" else 7.0


func _appear() -> void:
	for i in 40:
		var c := world.worm_sand[world.rng.randi() % world.worm_sand.size()]
		if world.units.all(func(u): return u.cell.distance_squared_to(c) > 256):
			pos = Iso.center(c)
			state = State.ROAM
			clock = 90.0
			_listen = 3.0
			path.clear()
			return
	clock = 10.0


func _leave() -> void:
	state = State.AWAY
	prey = null
	bait = null
	path.clear()
	clock = world.rng.randf_range(50.0, 90.0)


## A thumper beats: the worm comes, from wherever it is.
func call_to(thumper: Unit) -> bool:
	if state == State.STRIKE:
		return false
	if state == State.AWAY:
		if not _surface_near(thumper, 12.0, thumper.def.traits.hears_from * 0.7):
			return false
	elif not _can_reach(thumper):
		return false
	bait = thumper
	prey = thumper
	state = State.HUNT
	clock = 40.0
	_listen = 0.0
	path.clear()
	world.wormsign.emit(self, prey)
	return true


func _surface_near(u: Unit, from: float, to: float) -> bool:
	for i in 200:
		var c := world.worm_sand[world.rng.randi() % world.worm_sand.size()]
		var d := Vector2(c).distance_to(u.pos)
		if d > from and d < to:
			pos = Iso.center(c)
			if _can_reach(u):
				return true
	return false


## Comes up from below because of a shield on the sand.
func rise_for(u: Unit, far: float) -> bool:
	if not _surface_near(u, far * 0.5, far):
		return false
	prey = u
	state = State.HUNT
	clock = 40.0
	_listen = 0.0
	path.clear()
	world.wormsign.emit(self, prey)
	return true


## Whoever drives close to the thumper is swallowed instead of it.
func _choose_near_bait() -> void:
	prey = bait
	var best := pos.distance_to(bait.pos)
	for u in world.units:
		if u != bait and not u.carried and not world.heroes.worm_spares(u) and u.pos.distance_to(bait.pos) < 5.0 and world.on_sand(u.cell) and u.pos.distance_to(pos) < best and _can_reach(u):
			best = u.pos.distance_to(pos)
			prey = u
	if prey != bait and world.time > _warned.get(prey.id, 0.0):
		_warned[prey.id] = world.time + 15.0
		world.wormsign.emit(self, prey)


func _wander() -> void:
	for i in 12:
		var c := world.worm_sand[world.rng.randi() % world.worm_sand.size()]
		if Vector2(c).distance_to(pos) < 26.0:
			path = _way(c)
			if not path.is_empty():
				return


func _look_for_prey() -> void:
	var best := INF
	for u in world.units:
		var ear := hears(u)
		var d := u.pos.distance_to(pos)
		if d < ear and d / ear < best and _can_reach(u):
			best = d / ear
			prey = u
	if best < INF:
		state = State.HUNT
		clock = 40.0
		_listen = 0.0
		if world.time > _warned.get(prey.id, 0.0):
			_warned[prey.id] = world.time + 15.0
			world.wormsign.emit(self, prey)


func _can_reach(u: Unit) -> bool:
	var way := _way(u.cell)
	var last := Vector2(way[-1]) if not way.is_empty() else pos - Vector2(0.5, 0.5)
	return last.distance_to(Vector2(u.cell)) < 1.0


func _hunt(dt: float) -> void:
	clock -= dt
	if bait and not bait.alive:
		bait = null
	if bait and (not prey.alive or prey.carried or not world.on_sand(prey.cell)):
		prey = bait
	if not prey.alive or prey.carried or not world.on_sand(prey.cell) or clock <= 0.0 or world.heroes.worm_spares(prey):
		prey = null
		state = State.ROAM
		clock = 45.0
		_listen = 2.0
		path.clear()
		return
	if prey.pos.distance_to(pos) < 0.45:
		state = State.STRIKE
		clock = 0.0
		world.worm_strikes.emit(self)
		return
	_listen -= dt
	if _listen <= 0.0:
		_listen = 0.4
		if bait:
			_choose_near_bait()
		path = _way(prey.cell)
		if path.is_empty() and prey.pos.distance_to(pos) > 1.6:
			clock -= 5.0
	if path.size() <= 1 and prey.pos.distance_to(pos) < 1.8:
		_swim(prey.pos, HUNT_SPEED * dt)
	else:
		_go(HUNT_SPEED * dt)


func _bite() -> void:
	for u: Unit in world.units.duplicate():
		if u.alive and not u.carried and u.leap.is_empty() and u.pos.distance_to(pos) < wide and world.on_sand(u.cell) and not u.def.traits.has("worm_safe_radius") and not (spares and u.side == caller):
			eaten += 1
			if caller and u.side != caller:
				caller.stats.killed += 1
			world.swallow(u)


func _way(to: Vector2i) -> Array[Vector2i]:
	var p := world.worm_grid.get_id_path(Vector2i(pos.floor()), to, true)
	if not p.is_empty():
		p.remove_at(0)
	return p


func _go(far: float) -> void:
	if path.is_empty():
		return
	var to := Iso.center(path[0])
	_swim(to, far)
	if pos.distance_to(to) < 0.05:
		path.remove_at(0)


func _swim(to: Vector2, far: float) -> void:
	if pos.distance_to(to) > 0.02:
		heading = rotate_toward(heading, (to - pos).angle(), far * 2.5)
	pos = pos.move_toward(to, far)
