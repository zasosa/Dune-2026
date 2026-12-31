class_name Aircraft
extends Unit
## Something that flies. It has a layer of its own above the ground: it claims no tiles, crosses everything and only
## keeps clear of other aircraft. Armed ones attack, fly home, reload on a landing pad and wait there.
## Carryalls work on their own: they fly harvesters to the spice and back and lift them away from worms.

enum State { PAD, FLY, LAND }

const RISE := 1.1                      ## seconds to climb from the ground to full height
const ROOM := 1.9                      ## tiles that aircraft keep between each other
const LOW := 0.22                      ## height at which a carryall takes or sets down its load
const REARM := 2.0                     ## seconds on the pad for each rocket
const MEND := 0.05                     ## share of its health repaired each second on the pad
const WAIT := 5.0                      ## seconds it hovers without an order before it flies home
const SHORTEST := 9                    ## a carryall does not come for shorter trips, in tiles

var world: World
var state := State.FLY
var alt := 1.0                         ## 0 on the ground, 1 at full height
var vel := Vector2.ZERO
var to := Vector2.ZERO                 ## where it flies or hovers
var home: Building                     ## the airfield whose pad it has, or is flying to
var pad := -1
var ammo := 0
var rearm := 0.0
var idle := 0.0
var turning := 0.0                     ## seconds it still flies straight on after passing its target
var guard := false                     ## the player sent it here, so it stays
var no_pad := 0.0                      ## seconds in which it leaves the pads to others
# carryall
var load: Unit                         ## harvester that it fetches or carries
var escort: Unit                       ## harvester that will soon be full; it hovers beside it already
var trip := {}                         ## {why, job, goal, spot, waited}
var bend := 0.0                        ## how hard it turns, for the picture


func setup(w: World, k: String, s: Side) -> void:
	world = w
	id = w.id()
	kind = k
	side = s
	owner = s
	def = Catalog.info(k, s.house)
	hp = def.hp
	ammo = max_ammo()


func max_ammo() -> int:
	return int(def.traits.get("ammo", 0))


func put(p: Vector2) -> void:
	pos = p
	shown = p
	before = p
	to = p
	cell = Vector2i(p.floor())
	next = cell


## On the ground it is a light target for every weapon, in the air only for those that can hit aircraft.
func armor() -> String:
	return "air" if alt > 0.15 else "light"


func aloft() -> bool:
	return alt > 0.15


func moving() -> bool:
	return vel.length() > 0.3


func parked() -> bool:
	return state == State.PAD


func carrying() -> bool:
	return load != null and load.carried


func fly_to(p: Vector2) -> void:
	_drop_plans()
	escort = null
	order = Order.MOVE
	guard = true
	target = null
	to = p
	_take_off()


func attack(what: RefCounted) -> void:
	if ammo <= 0:
		return
	_drop_plans()
	order = Order.ATTACK
	target = what
	turning = 0.0
	_take_off()


func halt() -> void:
	_drop_plans()
	escort = null
	order = Order.IDLE
	target = null
	guard = true
	to = pos
	if state == State.LAND:
		_take_off()


func go_home() -> bool:
	target = null
	order = Order.IDLE
	guard = false
	if home and home.alive:
		return true
	return _get_pad()


## The pad is free again as soon as it leaves the ground.
func _take_off() -> void:
	if home and home.pads.size() > pad and pad >= 0 and home.pads[pad] == self:
		home.pads[pad] = null
	home = null
	pad = -1
	state = State.FLY
	idle = 0.0


func _get_pad() -> bool:
	if no_pad > 0.0:
		return false
	var best: Building = null
	var fields := world.buildings.filter(func(b): return b.side == side and not b.pads.is_empty())
	for b: Building in fields:
		if b.pads.has(null) and (best == null or b.distance_to(pos) < best.distance_to(pos)):
			best = b
	if best == null and armed():                      # a resting carryall makes room
		for b: Building in fields:
			for a in b.pads:
				if a and a.kind == "carryall":
					a._take_off()
					a.no_pad = 15.0
					a.to = b.middle() + Vector2(3.5, 0).rotated(a.id)
					best = b
					break
			if best:
				break
	if best == null:
		return false
	pad = best.pads.find(null)
	best.pads[pad] = self
	home = best
	return true


## Forgets what it was doing on its own.
func _drop_plans() -> void:
	if load and not load.carried:
		_let_go()


func step(dt: float) -> void:
	reload = maxf(0.0, reload - dt)
	no_pad = maxf(0.0, no_pad - dt)
	fired += dt
	before = shown
	if home and not home.alive:
		_take_off()
		to = pos
	if target and (not target.alive or (target is Unit and (target.side == side or target.carried or not world.seen(target, side)))):
		target = null
		if order == Order.ATTACK:
			order = Order.IDLE
			guard = false
			to = pos
	if kind == "carryall":
		_serve(dt)
	else:
		_strike(dt)
	match state:
		State.PAD:
			_rest(dt)
		State.LAND:
			_land(dt)
		State.FLY:
			if not (load and trip.get("down", false)):
				alt = minf(1.0, alt + dt / RISE)
			if home:
				to = home.pad_at(pad)
				if pos.distance_to(to) < 0.25 and vel.length() < 1.2:
					state = State.LAND
	if state == State.FLY and alt > 0.35 or trip.get("down", false):
		_fly(dt)
	shown = pos
	cell = Vector2i(pos.floor()).clamp(Vector2i.ZERO, Vector2i.ONE * (world.size - 1))
	next = cell
	speed = vel.length()
	aim = facing
	if load and load.carried:
		load.pos = pos
		load.shown = pos
		load.before = before
		load.facing = facing


func _rest(dt: float) -> void:
	alt = 0.0
	vel = Vector2.ZERO
	var pace := 0.5 if side.low_power() else 1.0
	if hp < max_hp():
		hp = minf(max_hp(), hp + max_hp() * MEND * pace * dt)
	if ammo < max_ammo():
		rearm += dt * pace
		if rearm >= REARM:
			rearm = 0.0
			ammo += 1


func _land(dt: float) -> void:
	vel = Vector2.ZERO
	pos = pos.lerp(to, 1.0 - exp(-dt / 0.2))
	facing = rotate_toward(facing, PI / 4.0, def.turn * 0.7 * dt)
	alt = maxf(0.0, alt - dt / RISE)
	if alt <= 0.0:
		pos = to
		state = State.PAD
		rearm = 0.0


## Speeds up, brakes in time and gives way to other aircraft.
func _fly(dt: float) -> void:
	var way := to - pos
	var far := way.length()
	var want := Vector2.ZERO
	if target and order == Order.ATTACK or turning > 0.0:
		want = Vector2.from_angle(facing) * def.speed        # attack runs are flown at full speed, straight ahead
	elif far > 0.03:
		want = way / far * minf(def.speed, sqrt(2.0 * def.pull * 0.8 * far))
		if far < 0.6:
			want = way * 2.5
	if not trip.get("down", false) and not (home and far < 2.5):       # neighbouring pads are closer than aircraft fly
		for o in world.air:
			if o != self and o.alt > 0.35 and o.pos.distance_squared_to(pos) < ROOM * ROOM:
				var off: Vector2 = pos - o.pos
				if off.length() < 0.01:
					off = Vector2.from_angle(id)
				want += off.normalized() * (ROOM - off.length()) * 3.0
	vel = vel.move_toward(want, def.pull * dt)
	pos = (pos + vel * dt).clamp(Vector2(1, 1), Vector2.ONE * (world.size - 1.0))
	var was := facing
	if turning <= 0.0:
		if target and order == Order.ATTACK:
			facing = rotate_toward(facing, (target.middle() - pos).angle(), def.turn * dt)
		elif vel.length() > 0.7 and far > 0.5:
			facing = rotate_toward(facing, vel.angle(), def.turn * dt)
	bend = lerpf(bend, angle_difference(was, facing) / dt, 1.0 - exp(-dt / 0.2))


# ---------------------------------------------------------------- armed aircraft

func _strike(dt: float) -> void:
	turning = maxf(0.0, turning - dt)
	if ammo <= 0 and state == State.FLY and home == null:
		if turning <= 0.0 and not go_home():
			to = _near_home()                             # no free pad: it circles without weapons
		return
	think -= dt
	if state == State.FLY and home == null and order in [Order.IDLE, Order.MOVE, Order.HUNT]:
		if think <= 0.0:
			think = 0.4
			var foe := world._nearest_enemy(side, pos, def.sight if order != Order.MOVE else 0.0, order == Order.HUNT, def)
			if foe and ammo > 0:
				order = Order.ATTACK
				target = foe
				return
		if pos.distance_to(to) < 1.0:
			if order == Order.HUNT:
				guard = false
			order = Order.IDLE
			idle += dt
			if not guard and idle > WAIT and not go_home():
				to = _near_home()
				idle = 0.0
	if target == null or order != Order.ATTACK or state != State.FLY or alt < 0.9:
		return
	idle = 0.0
	var d: float = target.distance_to(pos)
	var off := absf(angle_difference(facing, (target.middle() - pos).angle()))
	if turning <= 0.0 and d < 1.0:
		turning = 0.75                                    # over it and on, then round again
	if turning <= 0.0 and d <= def.reach and off < 0.16 and reload <= 0.0:
		reload = def.reload
		fired = 0.0
		ammo -= 1
		world._shoot(side, pos, target, def, height(), 0.4, self)
		if ammo <= 0:
			target = null
			order = Order.IDLE
			guard = false
			turning = 0.5


func _near_home() -> Vector2:
	var best: Building = null
	for b in world.buildings:
		if b.side == side and (best == null or b.kind == "airfield"):
			best = b
	return best.middle() + Vector2(4.0, 0).rotated(id * 1.3) if best else pos


# ---------------------------------------------------------------- carryalls

func _serve(dt: float) -> void:
	if load == null:
		think -= dt
		if order == Order.MOVE and pos.distance_to(to) > 0.8 and state == State.FLY:
			return                                        # first where the player sent it
		if order == Order.MOVE:
			order = Order.IDLE
		if think <= 0.0:
			think = 0.5
			_look_for_work()
			if load == null and not guard:
				_go_and_wait()
		if load:
			escort = null
		elif escort:
			to = escort.pos + Vector2(1.2, -1.2)
		elif state == State.FLY and home == null:
			idle += dt
			if idle > (20.0 if guard else 2.0) and not go_home():
				to = _near_home()
				idle = 0.0
		return
	if load.carried:
		_bring(dt)
	else:
		_fetch(dt)


## Whoever is nearly full far away from a refinery needs it next.
func _go_and_wait() -> void:
	if escort and (not escort.alive or escort.side != side or escort.lift or escort.job not in ["fill", "seek", "go", "return", "wait"] or escort.cargo < 50.0 or escort.order != Order.HARVEST):
		escort = null
	if escort:
		return
	var home_of := _refinery()
	if home_of == null:
		return
	for u in world.units:
		if u.kind == "harvester" and u.side == side and u.job in ["fill", "wait"] and u.cargo > 60.0 and home_of.distance_to(u.pos) > 13.0 and not world.air.any(func(a): return a.escort == u or a.load == u):
			escort = u
			_take_off()
			return


func _hunted(u: Unit) -> bool:
	return world.worms.any(func(w): return w.prey == u and w.state in [Worm.State.HUNT, Worm.State.STRIKE])


## Worms first, then full harvesters on their way home, then empty ones on a long way to the spice.
func _look_for_work() -> void:
	var best := INF
	var found: Unit = null
	var why := ""
	for u in world.units:
		if u.kind != "harvester" or u.side != side or u.order != Order.HARVEST or u.lift or u.carried:
			continue
		var reason := ""
		var cost := pos.distance_to(u.pos)
		if _hunted(u):
			reason = "worm"
			cost -= 1000.0
		elif u.job in ["dock", "go"] and u.path.size() >= SHORTEST:
			var mine: float = (pos.distance_to(u.pos) + u.pos.distance_to(Iso.center(u.goal))) / def.speed + 3.0
			if mine > u.path.size() / u.def.speed * 0.9:
				continue
			reason = u.job
			cost -= 200.0 if u.job == "dock" else 0.0
		if reason != "" and cost < best:
			best = cost
			found = u
			why = reason
	if found:
		load = found
		found.lift = self
		trip = {why = why, job = found.job, goal = found.goal, waited = 0.0}
		order = Order.IDLE
		guard = false
		_take_off()


## The harvester goes on by itself.
func _let_go() -> void:
	if load:
		load.lift = null
		if load.held:
			load.held = false
			if load.order == Order.HARVEST and load.job in ["go", "dock"]:
				world.send(load, trip.goal)
	load = null
	trip = {}
	idle = 0.0
	to = pos


func _fetch(dt: float) -> void:
	var u := load
	var wanted: bool = u.alive and u.side == side and u.order == Order.HARVEST and (u.job == trip.job or trip.why == "worm")
	if wanted and not u.held:
		wanted = _hunted(u) if trip.why == "worm" else u.path.size() >= 4
	if not wanted:
		_let_go()
		return
	to = u.pos
	if u.moving() and not u.held:                         # meets it a little ahead
		to += Vector2.from_angle(u.facing) * minf(2.0, pos.distance_to(u.pos) * 0.3)
	var d := pos.distance_to(u.pos)
	if d < 1.6 and not u.held:
		u.held = true
		u.path.clear()
		u.goal = u.next
	if u.held and not u.moving() and u.shown == u.pos and d < 0.15 and alt >= LOW:
		trip.down = true
		vel = vel * 0.8
		alt = maxf(LOW, alt - dt / RISE)
		facing = rotate_toward(facing, u.facing, def.turn * dt)
		if alt <= LOW and absf(angle_difference(facing, u.facing)) < 0.2:
			u.held = false
			u.carried = true
			u.goal = trip.goal if u.job in ["go", "dock"] else u.cell
			u.claim = World.NOWHERE
			trip.down = false
			trip.spot = Vector2i(-1, -1)
			world.lifted.emit(u)
	elif not u.held:
		trip.down = false


## Where the harvester wants to be. The player may have given it a new order on the way.
func _goal_of_trip() -> Vector2i:
	if load.order != Order.HARVEST or (trip.why != "worm" and load.job in ["go", "dock"]):
		return load.goal
	var b := _refinery()
	return b.door + Vector2i(1, 4) if b else Vector2i(_near_home().floor())


func _refinery() -> Building:
	var best: Building = null
	for b in world.buildings:
		if b.side == side and b.kind == "refinery" and (best == null or b.distance_to(pos) < best.distance_to(pos)):
			best = b
	return best


func _bring(dt: float) -> void:
	var u := load
	if not u.alive:
		load = null
		trip = {}
		return
	var goal := _goal_of_trip()
	if trip.spot.x < 0:
		to = Iso.center(goal)
		if pos.distance_to(to) > 1.0:
			return
		trip.waited += dt
		var nav: Nav = world.navs["harvester"]
		if nav.open(goal) and world.area_free(nav.box_at(goal), u):
			trip.spot = goal
		elif trip.why == "dock" and trip.waited < 3.0:
			var door: Array[Rect2] = [nav.box_at(goal)]
			for o in world.claims_hit(door[0], u):
				if o.side == side and o.parked():
					var away := world.free_cell(o.kind, o.cell, o, door, 12, false, o.cell)
					if away.x >= 0:
						world.send(o, away)
			return
		else:
			trip.spot = world.free_cell("harvester", goal, u, [], 14, u.job == "dock")
			if trip.spot.x < 0:
				return
		u.claim = nav.box_at(trip.spot)                   # nobody drives there while it comes down
		return
	to = Iso.center(trip.spot)
	if pos.distance_to(to) > 0.12 and not trip.down:
		return
	trip.down = true
	alt = maxf(LOW, alt - dt / RISE)
	if alt > LOW:
		return
	set_down(trip.spot)
	if trip.why == "worm" and u.order == Order.HARVEST:
		u.job = "return" if u.cargo > 30.0 else "flee"
		u.think = 4.0
	idle = -7.0 if trip.why == "dock" else 0.0           # it will be empty in a moment and want to go back
	trip = {}
	load = null
	think = 0.3


## The harvester stands on the ground again and does what it was doing, or what it was told in the meantime.
func set_down(at: Vector2i) -> void:
	var u := load
	u.carried = false
	u.lift = null
	u.cell = at
	u.next = at
	u.pos = Iso.center(at)
	u.shown = u.pos
	u.before = u.pos
	u.speed = 0.0
	u.over = 0.0
	u.path.clear()
	u.claim = world.navs["harvester"].box_at(at)
	u.goal = at


## Shot down: the harvester falls and is damaged, unless there is no room for it at all.
func lose_load() -> void:
	if load == null:
		return
	if not load.carried:
		_let_go()
		return
	var u := load
	var at := world.free_cell("harvester", cell, u, [], 14, true)
	if at.x < 0:
		load = null
		u.owner.stats.lost += 1
		world._take_away(u)
		return
	var asked := u.goal
	set_down(at)
	if u.order == Order.MOVE:
		world.send(u, asked)
	u.hp = maxf(1.0, u.hp - u.max_hp() * 0.4)
	if u.order == Order.HARVEST and u.job != "dock":
		u.job = "seek"
	load = null


## Height above the ground in pixels.
func height() -> float:
	return smoothstep(0.0, 1.0, alt) * Iso.SKY
