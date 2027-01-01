class_name HeroBrain
extends RefCounted
## How a computer player uses the power of its hero. Called about once a second.


static func think(w: World, u: Unit) -> void:
	if u.wait > 0.0 or not u.plan.is_empty() or u.hideout or not u.leap.is_empty():
		return
	match w.heroes.power_of(u):
		"call_worm": _call(w, u)
		"leap": _leap(w, u)
		"shield": _shield(w, u)


static func _foes(w: World, u: Unit, far: float) -> Array[Unit]:
	return w.units.filter(func(o): return o.side != u.side and not o.carried and o.pos.distance_to(u.pos) <= far and w.seen(o, u.side) and not w.fooled(o, u.side))


## Where the worm would swallow the most. Whoever is driving will be gone by then, so they count little.
static func _call(w: World, u: Unit) -> void:
	var tr: Dictionary = u.def.traits
	var near := _foes(w, u, tr.power_reach + 4.0)
	var best := 260.0
	var at := Vector2i(-1, -1)
	for o in near:
		if not w.open_sand(o.cell):
			continue
		var worth := 0.0
		for p in near:
			if p.pos.distance_to(Iso.center(o.cell)) < tr.swallow_radius and w.on_sand(p.cell) and not p.def.traits.has("worm_safe_radius"):
				worth += p.def.cost * p.hp / p.max_hp() * (0.3 if p.moving() else 1.0)
		if worth > best:
			best = worth
			at = o.cell
	if at.x >= 0:
		_keep_order(w, u, at)


static func _leap(w: World, u: Unit) -> void:
	var tr: Dictionary = u.def.traits
	var best := 90.0
	var prey: Unit = null
	for o in _foes(w, u, tr.power_reach + 1.0):
		var harm: float = tr.leap_damage_hero if Heroes.is_hero(o) else o.hp if o.def.foot else tr.leap_damage_vehicle
		var worth: float = o.def.cost * minf(harm, o.hp) / o.max_hp() * (1.5 if harm >= o.hp else 1.0) - 15.0 * o.pos.distance_to(u.pos)
		if worth > best:
			best = worth
			prey = o
	if prey:
		_keep_order(w, u, prey)


## Up it goes when several friends are close and somebody shoots at them. On sand only in real need.
static func _shield(w: World, u: Unit) -> void:
	var friends := w.units.filter(func(o): return o.side == u.side and o != u and o.armed() and o.pos.distance_to(u.pos) <= u.def.traits.shield_radius).size()
	var guns := _foes(w, u, 8.5).filter(func(o): return o.armed() and o.pos.distance_to(u.pos) > u.def.traits.shield_radius).size()
	guns += 2 * w.buildings.filter(func(b): return b.side != u.side and b.kind == "rocket_post" and w.sight.knows(u.side, b) and b.distance_to(u.pos) < 8.0).size()
	var hurting := u.quiet < 1.5 and u.hp < u.max_hp() * 0.6
	if guns >= 2 and (friends >= 2 or hurting) and (hurting or w.worms.is_empty() or not w.on_sand(u.cell)):
		w.heroes.use(u)


## The power interrupts an attack; afterwards it goes on.
static func _keep_order(w: World, u: Unit, what: Variant) -> void:
	w.heroes.use(u, what, u.hunt_goal if u.order == Unit.Order.HUNT else null)


## The Face Dancer's round: copy a soldier, slip into the best building, come home, wait.
static func sneak(w: World, u: Unit, home: Vector2i) -> void:
	if u.hideout or not u.plan.is_empty():
		return
	if u.guise.is_empty():
		var hunted := u.quiet < 4.0
		if u.door_wait > 12.0 or u.wait > 0.0 or hunted:
			if u.pos.distance_to(home) > 9.0 and u.parked():
				w.order_move([u] as Array[Unit], home)
			return
		var whom: Unit = null
		for o in w.units:
			if o.side != u.side and not o.side.beaten and not o.carried and o.def.foot and not Heroes.is_hero(o) and w.seen(o, u.side) and (whom == null or o.pos.distance_to(u.pos) < whom.pos.distance_to(u.pos)):
				whom = o
		if whom and u.hp > u.max_hp() * 0.7:
			w.heroes.use(u, whom)
		return
	if u.door_wait > 0.0:
		return
	var best := -INF
	var into: Building = null
	for b in w.buildings:
		if b.side != u.guise.side or not w.sight.knows(u.side, b) or not b.kind in Heroes.DOORS or b.dark > 0.0 or b.stopped > 0.0:
			continue
		var worth: float = {"refinery": minf(500.0, b.side.credits * 0.2) * 1.5, "power": 260.0 if b.side.made - b.side.used < 100 else 90.0, "works": 240.0, "barracks": 150.0, "radar": (120.0 if b.side.human or w.sight.on else 0.0)}[b.kind]
		worth -= b.distance_to(u.pos) * 2.0
		if w.buildings.any(func(p): return p.side == b.side and p.kind == "rocket_post" and p.middle().distance_to(b.middle()) < 4.0):
			worth -= 150.0
		if worth > best:
			best = worth
			into = b
	if into:
		w.heroes.order_enter(u, into)
