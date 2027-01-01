class_name Heroes
extends RefCounted
## The four heroes: one of a kind, each with a power of their own. Rules and first numbers after the plan
## the owner approved on 2027-01-01; the numbers themselves are in units.json.
## A power can be asked for from anywhere. The hero first walks close enough (Unit.plan) and then uses it.

const LEAP := 0.42                     ## seconds in the air
const CROUCH := 0.26                   ## and before that on the ground
const ENTER := 1.7                     ## how close to the walls the Face Dancer has to get
const DOORS := ["refinery", "power", "radar", "barracks", "works"]      ## buildings the Face Dancer can do something in

var world: World
var calls: Array[Worm] = []            ## worms on their way to a spot someone chose
var domes: Array[Unit] = []            ## heroes with their shield up


func _init(w: World) -> void:
	world = w


static func is_hero(u: RefCounted) -> bool:
	return u is Unit and u.def.traits.has("hero")


static func hero_of(house: String) -> String:
	for kind: String in Catalog.units(house):
		if Catalog.units(house)[kind].traits.has("hero"):
			return kind
	return ""


func living(side: Side) -> Unit:
	for u in world.units:
		if u.owner == side and is_hero(u):
			return u
	return null


## Why no hero can be trained right now, in the words of the build menu. Empty if one can.
func why_not_train(side: Side, kind: String) -> String:
	if not Catalog.units(side.house)[kind].traits.has("hero"):
		return ""
	if living(side):
		return "In the battle"
	if world.time < side.hero_back:
		return "Back in %d s" % ceili(side.hero_back - world.time)
	return ""


func fell(u: Unit) -> void:
	u.owner.hero_back = world.time + u.def.traits.retrain_seconds
	domes.erase(u)
	u.hideout = null


func step(dt: float) -> void:
	domes.clear()
	for u in world.units:
		if u.shield > 0.0:
			domes.append(u)
	for w: Worm in calls.duplicate():
		w.step(dt)
		if w.state == Worm.State.AWAY:
			calls.erase(w)


## Waiting times, healing and plans of one hero. True while the hero is busy and does nothing else.
func run(u: Unit, dt: float) -> bool:
	u.wait = maxf(0.0, u.wait - dt)
	u.door_wait = maxf(0.0, u.door_wait - dt)
	u.quiet += dt
	u.shield = maxf(0.0, u.shield - dt)
	if u.quiet > u.def.traits.heal_after:
		u.hp = minf(u.max_hp(), u.hp + u.def.traits.heal_per_second * dt)
	if u.hideout:
		_hide(u, dt)
		return true
	if not u.leap.is_empty():
		_soar(u, dt)
		return true
	if not u.guise.is_empty():
		_risk(u)
	if not u.plan.is_empty():
		_follow_plan(u, dt)
	return false


# ---------------------------------------------------------------- using a power

func power_of(u: Unit) -> String:
	return u.def.traits.get("power", "")


## Why this power cannot be used on `what` (a unit or a tile) at all, however close the hero gets.
func why_not(u: Unit, what: Variant = null) -> String:
	if u.hideout:
		return "%s is inside a building" % u.def.name
	if u.wait > 0.0:
		return "Ready in %d seconds" % ceili(u.wait)
	match power_of(u):
		"call_worm":
			if not what is Vector2i or not world.sight.uncovered(u.side, what):
				return "Choose sand you have explored"
			if not world.open_sand(what):
				return "A worm needs open sand"
		"leap":
			if not what is Unit or what is Aircraft or what.carried or not what.alive or what.side == u.side or not world.seen(what, u.side) or world.fooled(what, u.side):
				return "Choose an enemy unit on the ground"
		"disguise":
			if not u.guise.is_empty():
				return "Already in disguise"
			if not what is Unit or what is Aircraft or what.side == u.side or not what.def.foot or is_hero(what) or not what.alive or not world.seen(what, u.side):
				return "Choose an enemy soldier to copy"
	return ""


## Uses the power, now or as soon as the hero is close enough. Returns the reason if it is not possible.
func use(u: Unit, what: Variant = null, then: Variant = null) -> String:
	var why := why_not(u, what)
	if why != "":
		return why
	if power_of(u) == "shield":
		_raise(u)
		return ""
	u.plan = {what = what, then = then}
	u.target = null
	u.order = Unit.Order.MOVE
	u.path.clear()
	u.goal = u.next
	u.plan_think = 0.0
	_follow_plan(u, 0.0)
	return ""


func why_not_enter(u: Unit, b: Building) -> String:
	if power_of(u) != "disguise" or b.side == u.side:
		return "no"
	if not b.kind in DOORS:
		return "The Face Dancer can do nothing in a %s" % b.def.name
	if u.door_wait > 0.0:
		return "Can enter a building again in %d seconds" % ceili(u.door_wait)
	return ""


func order_enter(u: Unit, b: Building) -> String:
	var why := why_not_enter(u, b)
	if why != "":
		return why
	u.plan = {enter = b}
	u.target = null
	u.order = Unit.Order.MOVE
	u.path.clear()
	u.goal = u.next
	u.plan_think = 0.0
	return ""


func _follow_plan(u: Unit, dt: float) -> void:
	u.plan_think -= dt
	if u.plan_think > 0.0:
		return
	u.plan_think = 0.3
	if u.plan.has("enter"):
		var b: Building = u.plan.enter
		if not b.alive or b.side == u.side:
			u.plan = {}
		elif b.distance_to(u.pos) <= ENTER:
			if u.moving():
				u.path.clear()
				u.goal = u.next
			else:
				_enter(u, b)
		elif u.parked() or u.path.is_empty():
			_walk(u, world._wall_spot(u, b))
		return
	if why_not(u, u.plan.what) != "":
		u.plan = {}
		return
	var on_tile: bool = u.plan.what is Vector2i
	var at: Vector2 = Iso.center(u.plan.what) if on_tile else u.plan.what.pos
	if at.distance_to(u.pos) <= u.def.traits.power_reach:
		if u.moving():
			u.path.clear()
			u.goal = u.next
			u.plan_think = 0.0
			return
		var what: Variant = u.plan.what
		match power_of(u):
			"call_worm": _call(u, what)
			"leap":
				if not _jump(u, what):
					return                     # no room to land yet
				u.leap.then = u.plan.get("then")
			"disguise": _copy(u, what)
		_go_on(u, u.plan.get("then"))
		u.plan = {}
	elif u.parked() or Vector2(u.goal).distance_to(at) > u.def.traits.power_reach:
		var back: Vector2 = (u.pos - at).normalized() * (u.def.traits.power_reach - 1.0)
		_walk(u, world.free_cell(u.kind, Vector2i((at + back).floor()), u, [], 8, false, u.next))


func _go_on(u: Unit, to: Variant) -> void:
	if to is Vector2i and u.leap.is_empty():
		u.order = Unit.Order.HUNT
		u.hunt_goal = to


func _walk(u: Unit, to: Vector2i) -> void:
	if to.x < 0 or to == u.cell:
		u.tries += 1
		if u.tries > 12:
			u.plan = {}
		return
	var t := u.tries + 1
	world.send(u, to)
	u.tries = t
	u.order = Unit.Order.MOVE
	if t > 24:                                 # no way there
		u.plan = {}


# ---------------------------------------------------------------- Muad'Dib

func _call(u: Unit, at: Vector2i) -> void:
	u.wait = u.def.traits.cooldown
	u.quiet = 0.0
	u.reload = u.def.traits.warning_seconds     # the raised knife does not shoot
	var w := Worm.new()
	w.world = world
	w.caller = u.side
	w.spares = u.def.traits.spares_own
	w.wide = u.def.traits.swallow_radius
	w.pos = Iso.center(at)
	w.state = Worm.State.CALLED
	w.clock = u.def.traits.warning_seconds
	calls.append(w)
	world.sight.flare(u.side, w.pos, w.wide + 1.5, w.clock + Worm.STRIKE + 0.5)
	world.worm_called.emit(w)


## Worms leave Muad'Dib and the soldiers around him alone.
func worm_spares(u: Unit) -> bool:
	if u.def.traits.has("worm_safe_radius"):
		return true
	if not u.def.foot or u.planted > 0.0:
		return false
	for o in world.units:
		if o.side == u.side and o.def.traits.has("worm_safe_radius") and o.pos.distance_to(u.pos) <= o.def.traits.worm_safe_radius:
			return true
	return false


# ---------------------------------------------------------------- Feyd-Rautha

func _jump(u: Unit, prey: Unit) -> bool:
	var to := world.free_cell(u.kind, prey.cell, u, [], 4, true)
	if to.x < 0:
		return false
	u.wait = u.def.traits.cooldown
	u.quiet = 0.0
	u.leap = {from = u.pos, to = to, age = -CROUCH, prey = prey}
	u.path.clear()
	u.cell = to
	u.next = to
	u.goal = to
	u.claim = world.navs[u.kind].box_at(to)      # the landing place is his from now on
	u.facing = (prey.pos - u.pos).angle()
	u.aim = u.facing
	world.leapt.emit(u)
	return true


func _soar(u: Unit, dt: float) -> void:
	u.leap.age += dt
	var t := clampf(u.leap.age / LEAP, 0.0, 1.0)
	u.before = u.shown
	u.pos = u.leap.from.lerp(Iso.center(u.leap.to), t)
	u.shown = u.pos
	if t < 1.0:
		return
	var prey: Unit = u.leap.prey
	var then: Variant = u.leap.get("then")
	u.leap = {}
	u.order = Unit.Order.IDLE
	_go_on(u, then)
	u.speed = 0.0
	u.fired = 0.0
	if prey.alive and not prey.carried and prey.pos.distance_to(u.pos) < 3.6:
		var tr: Dictionary = u.def.traits
		world.hurt(prey, tr.leap_damage_hero if is_hero(prey) else prey.hp if prey.def.foot else tr.leap_damage_vehicle, u.side)
		if not prey.alive:
			u.wait = tr.cooldown_after_kill
			u.hp = minf(u.max_hp(), u.hp + tr.heal_on_kill)
		elif prey.alive:
			u.target = prey
	world.struck.emit(u, prey)


# ---------------------------------------------------------------- Duncan Idaho

func _raise(u: Unit) -> void:
	u.wait = u.def.traits.cooldown
	u.shield = u.def.traits.shield_seconds
	domes.append(u)
	world.shielded.emit(u)
	if world.on_sand(u.cell):                  # a shield on the sand drives the worms mad, also those that are far down
		for w in world.worms:
			if w.state == Worm.State.AWAY and w.rise_for(u, u.def.traits.worm_hears_from):
				break


## Does a shield stop this shot, which has come as far as `at`? Shots from inside go out, blades come through.
func stops(s: Dictionary, at: Vector2) -> bool:
	if s.kind == "blade":
		return false
	for u in domes:
		if u.alive and at.distance_to(u.pos) <= u.def.traits.shield_radius and s.from.distance_to(u.pos) > u.def.traits.shield_radius:
			return true
	return false


# ---------------------------------------------------------------- the Face Dancer

func _copy(u: Unit, whom: Unit) -> void:
	u.guise = {side = whom.side, kind = whom.kind}
	u.target = null
	for o in world.units:
		if o.side == whom.side and o.target == u:
			o.target = null
	world.masked.emit(u)


func unmask(u: Unit, why := "") -> void:
	if u.guise.is_empty():
		return
	u.guise = {}
	u.wait = u.def.traits.cooldown
	world.masked.emit(u)
	if why != "":
		world.notice.emit(u.side, why, "say:base_attacked")


## Rocket posts close by and enemy heroes see through the stolen face.
func _risk(u: Unit) -> void:
	var of: Side = u.guise.side
	if of.beaten:
		unmask(u)
		return
	for b in world.buildings:
		if b.side == of and b.kind == "rocket_post" and b.distance_to(u.pos) <= u.def.traits.seen_by_posts:
			unmask(u, "A Rocket Post has recognised your %s" % u.def.name)
			return
	for o in world.units:
		if o.side == of and is_hero(o) and not o.carried and o.pos.distance_to(u.pos) <= u.def.traits.seen_by_heroes:
			unmask(u, "%s has recognised your %s" % [o.def.name, u.def.name])
			return


func _enter(u: Unit, b: Building) -> void:
	var tr: Dictionary = u.def.traits
	u.plan = {}
	u.door_wait = tr.building_cooldown
	u.hideout = b
	u.inside = tr.inside_seconds
	u.carried = true                           # nowhere on the ground, like a harvester under a carryall
	u.claim = World.NOWHERE
	u.order = Unit.Order.IDLE
	u.target = null
	u.path.clear()
	u.goal = u.cell
	u.next = u.cell
	var what := ""
	match b.kind:
		"refinery":
			var loot := minf(b.side.credits * tr.steal_share, tr.steal_max)
			b.side.credits -= loot
			u.side.credits += loot
			what = "stole %d credits" % int(loot)
		"power":
			b.dark = tr.power_off_seconds
			what = "switched off a Power Plant for %d seconds" % int(b.dark)
		"radar":
			if world.sight.on:                   # looks through their eyes; they notice nothing of it on their map
				world.sight.spy(u.side, b.side, tr.radar_seconds)
				what = "tapped the radar for %d seconds" % int(tr.radar_seconds)
			else:
				b.side.radar_off = tr.radar_seconds
				what = "darkened the radar map for %d seconds" % int(tr.radar_seconds)
		_:
			b.stopped = tr.stop_seconds
			what = "stopped the %s for %d seconds" % [b.def.name, int(b.stopped)]
	world.notice.emit(u.side, "Your %s %s" % [u.def.name, what], "creditup")
	world.notice.emit(b.side, "A Face Dancer %s" % what, "say:base_attacked")
	world.sneaked.emit(u, b)


func _hide(u: Unit, dt: float) -> void:
	u.inside -= dt
	if u.inside > 0.0 and u.hideout.alive:
		return
	var b := u.hideout
	var spot := world.free_cell(u.kind, b.door if b.door.x >= 0 else u.cell, null, [], 14, true)
	if spot.x < 0:
		return                                 # waits for room
	var on_to := u.goal if u.goal != u.cell else Vector2i(-1, -1)
	u.hideout = null
	u.carried = false
	u.guise = {}
	u.wait = maxf(u.wait, u.def.traits.cooldown)
	u.path.clear()
	u.cell = spot
	u.next = spot
	u.goal = spot
	u.pos = Iso.center(spot)
	u.shown = u.pos
	u.before = u.pos
	u.claim = world.navs[u.kind].box_at(spot)
	world.sneaked.emit(u, b)
	if on_to.x >= 0:                           # an order given while nobody saw them
		world.send(u, on_to)
