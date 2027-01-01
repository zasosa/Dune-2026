class_name World
extends RefCounted
## The rules of the game, without any pictures. Everything visible listens to the signals below.
##
## Nothing overlaps because of one rule: each unit owns a claim, the screen area its picture fills on the way
## from its tile to the next one. A unit may only start towards a tile if that area is free of all other claims.

signal unit_added(u: Unit)
signal unit_removed(u: Unit)
signal building_added(b: Building)
signal building_removed(b: Building, sold: bool)
signal fired(from: Vector2, shot: Dictionary)
signal landed(shot: Dictionary)
signal notice(side: Side, text: String, sound: String)
signal under_attack(side: Side, where: Vector2)
signal finished(winner: Side)
signal defeated(side: Side)
signal paved
signal wormsign(worm: Worm, prey: Unit)
signal worm_strikes(worm: Worm)
signal turned(u: Unit)                ## gas made it change sides, or wore off
signal thumped(u: Unit)
signal lifted(u: Unit)                ## a carryall took it up
signal upgraded(side: Side)
signal hero_came(u: Unit)
signal worm_called(w: Worm)           ## Muad'Dib chose a spot
signal leapt(u: Unit)
signal struck(u: Unit, prey: Unit)    ## the end of a leap
signal shielded(u: Unit)
signal masked(u: Unit)                ## took on another face, or lost it
signal sneaked(u: Unit, b: Building)  ## went into a building or came out

const NOWHERE := Rect2(-1.0e6, -1.0e6, 1.0, 1.0)       ## claim of a unit that is not on the ground

const LAG := 0.14                     ## seconds the picture runs behind
const PULL := 4.0                     ## speeding up and braking, tiles per second squared
const BRAKE := 5.0
const SHOT_SPEED := {"bullet": 26.0, "shell": 15.0, "rocket": 8.5, "siege": 8.5, "sonic": 11.0, "plasma": 10.0, "gas": 8.5, "blade": 60.0, "dart": 17.0}
const HOMING := ["rocket", "siege", "plasma", "gas"]
const FUSE := 0.8                      ## seconds to set the charge
const CHARGE_REACH := 1.7              ## how close to the walls a saboteur has to get

var heroes := Heroes.new(self)
var sight := Sight.new()               ## set sight.on before setup() for fog of war
var map: Dictionary
var size := 0
var terrain: PackedStringArray
var ember := {}                       ## tile -> amount left
var ember_changed := {}               ## tiles the view should redraw
var spires := {}
var props: Array[Dictionary] = []      ## wrecks and bones: name, cell, flat, strips and bounds of the picture
var wreckage := {}                     ## tiles that a wreck closes
var sides: Array[Side] = []
var units: Array[Unit] = []
var air: Array[Aircraft] = []          ## aircraft are not among the units: nothing on the ground is in their way
var buildings: Array[Building] = []
var shots: Array[Dictionary] = []
var navs := {}
var taken := {}                       ## tile -> building
var time := 0.0
var over := false
var _looked := 0.0
var rng := RandomNumberGenerator.new()
var _ids := 0
var concrete := {}                    ## tile -> side that laid it. It stays when buildings go.
var _roads: Array[Rect2] = []
var worms_on := false                 ## set before setup()
var worms: Array[Worm] = []
var worm_grid := AStarGrid2D.new()
var worm_sand: Array[Vector2i] = []   ## open sand, one tile away from rock and needles


## `places` names the start place of each house; without it they take the first ones in order.
func setup(map_data: Dictionary, houses: Array, start_credits: float, seed_value := 1, places: Array = []) -> void:
	map = map_data
	size = int(map.size)
	terrain = PackedStringArray(map.terrain)
	rng.seed = seed_value
	for key: String in map.ember:
		var p := key.split(",")
		ember[Vector2i(int(p[0]), int(p[1]))] = float(map.ember[key])
	var kinds := {}
	for house: String in houses:
		kinds.merge(Catalog.units(house))
	for kind: String in kinds:
		if kinds[kind].from == "airfield":
			continue
		var nav := Nav.new()
		nav.setup(kind, size, terrain)
		navs[kind] = nav
	for s: Array in map.spires:
		var c := Vector2i(int(s[0]), int(s[1]))
		spires[c] = int(s[2])
		ember.erase(c)
		var strips: Array[Rect2] = [spire_rect(c)]
		for nav: Nav in navs.values():
			var cells := nav.tiles_touching(strips, strips[0])
			if not cells.has(c):
				cells.append(c)
			nav.close(cells)
	for p: Array in map.get("props", []):
		_add_prop(p[0], Vector2i(int(p[1]), int(p[2])))
	for i in houses.size():
		var side := Side.new()
		side.index = i
		side.house = houses[i]
		side.credits = start_credits
		sides.append(side)
	sight.setup(self)
	for i in houses.size():
		var side := sides[i]
		var place: Array = map.start[places[i] if places else i]
		var at := Vector2i(int(place[0]), int(place[1]))
		var yard := add_building("yard", side, at)
		yard.age = 99.0
		if Catalog.paves(side.house):         # the first yard comes on finished concrete
			_pave(side, yard.rect())
		yard.hp = yard.max_hp()
		for k: String in [Catalog.main_vehicle(side.house), Catalog.main_vehicle(side.house), "rifleman", "rifleman", "rifleman"]:
			var spot := free_cell(k, yard.door)
			if spot.x >= 0:
				add_unit(k, side, spot)
	if worms_on:
		_wake_worms()
	if sight.on:
		sight.start()


func _add_prop(title: String, cell: Vector2i) -> void:
	var d: Dictionary = Art.all().props[title]
	var middle := Iso.to_screen(Vector2(cell) + Vector2(d.foot[0], d.foot[1]) / 2.0)
	var flat: bool = d.blocks.is_empty()
	var strips: Array[Rect2] = []
	for s: Array in d.strips:
		strips.append(Rect2(middle + Vector2(s[0], s[1]), Vector2(s[2], s[3])))
	props.append({"name": title, "cell": cell, "middle": middle, "flat": flat, "strips": strips, "bounds": Art.bounds(strips)})
	if flat:
		return
	var tiles: Array[Vector2i] = []
	for t: Array in d.blocks:
		tiles.append(cell + Vector2i(int(t[0]), int(t[1])))
	for c in tiles:
		wreckage[c] = true
		ember.erase(c)
	for nav: Nav in navs.values():
		var cells := nav.tiles_touching(strips, props[-1].bounds)
		for c in tiles:
			if not cells.has(c):
				cells.append(c)
		nav.close(cells)


## One worm on a small map, two on a large one, three on a huge one. The first shows up when the bases stand.
func _wake_worms() -> void:
	worm_grid.region = Rect2i(0, 0, size, size)
	worm_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	worm_grid.update()
	for y in size:
		for x in size:
			var c := Vector2i(x, y)
			var open := x > 1 and y > 1 and x < size - 2 and y < size - 2
			if open:
				for q in ring(c, 1) + [c]:
					open = open and on_sand(q)
			worm_grid.set_point_solid(c, not open)
			if open:
				worm_sand.append(c)
	if worm_sand.size() < 40:
		return
	for i in 1 if size < 70 else 2 if size < 150 else 3:
		var w := Worm.new()
		w.setup(self, 150.0 + 60.0 * i)
		worms.append(w)


func on_sand(c: Vector2i) -> bool:
	return terrain[c.y][c.x] == "s" and not spires.has(c) and not wreckage.has(c)


## Sand where a worm can come up: a tile away from rock, needles and the edge of the map.
func open_sand(c: Vector2i) -> bool:
	if c.x < 2 or c.y < 2 or c.x >= size - 2 or c.y >= size - 2 or concrete.has(c):
		return false
	return (ring(c, 1) + [c]).all(func(q): return on_sand(q))


func swallow(u: Unit) -> void:
	u.owner.stats.lost += 1
	u.swallowed = true
	_take_away(u)
	notice.emit(u.side, "A sandworm swallowed your %s" % u.def.name, "say:swallowed")
	_check_end()


## Sends a unit to the nearest rock. A harvester goes back to work when the worm has lost interest.
func to_rock(u: Unit) -> void:
	for r in range(1, 26):
		for c in ring(u.cell, r):
			if c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and terrain[c.y][c.x] == "r" and navs[u.kind].open(c) and area_free(navs[u.kind].box_at(c), u) and navs[u.kind].connected(u.cell, c):
				if u.kind == "harvester":
					if u.job in ["wait", "dock"]:
						return              # it is on its way home anyway
					u.job = "flee"
					u.think = 5.0
				send(u, c)
				return


func spire_rect(c: Vector2i) -> Rect2:
	var d: Dictionary = Art.all().spires[str(spires[c])]
	var b: Array = d.box
	var foot := Vector2(d.foot[0], d.foot[1])           # stands on the middle of its tile
	return Rect2(Iso.center_on_screen(c) + Vector2(b[0], b[1]) - foot, Vector2(b[2] - b[0], b[3] - b[1]))


func enemies_of(s: Side) -> Array[Side]:
	return sides.filter(func(o): return o != s and not o.beaten)


func id() -> int:
	_ids += 1
	return _ids


# ---------------------------------------------------------------- units

func _take_away(u: Unit) -> void:
	u.alive = false
	if Heroes.is_hero(u):
		heroes.fell(u)
	_leave_door(u)
	if u is Aircraft:
		u.lose_load()
		u._take_off()
		air.erase(u)
	else:
		units.erase(u)
	unit_removed.emit(u)


func add_unit(kind: String, side: Side, cell: Vector2i) -> Unit:
	var u := Unit.new()
	u.id = id()
	u.kind = kind
	u.side = side
	u.owner = side
	u.def = Catalog.info(kind, side.house)
	u.hp = u.def.hp
	u.cell = cell
	u.next = cell
	u.goal = cell
	u.pos = Iso.center(cell)
	u.shown = u.pos
	u.before = u.pos
	u.claim = navs[kind].box_at(cell)
	u.patience = rng.randf_range(0.2, 0.5)
	if kind == "harvester":
		u.order = Unit.Order.HARVEST
	units.append(u)
	unit_added.emit(u)
	if Heroes.is_hero(u):
		hero_came.emit(u)
	return u


## `at` in tiles. With a landing pad it stands there, otherwise it is in the air.
func add_aircraft(kind: String, side: Side, at: Vector2, from: Building = null, pad := -1) -> Aircraft:
	var a := Aircraft.new()
	a.setup(self, kind, side)
	a.put(at)
	if from and pad >= 0:
		a.home = from
		a.pad = pad
		from.pads[pad] = a
		a.put(from.pad_at(pad))
		a.state = Aircraft.State.PAD
		a.alt = 0.0
	air.append(a)
	unit_added.emit(a)
	return a


func claims_hit(area: Rect2, skip: Unit = null) -> Array[Unit]:
	var hit: Array[Unit] = []
	for u in units:
		if u != skip and area.intersects(u.claim):
			hit.append(u)
	return hit


func area_free(area: Rect2, skip: Unit = null) -> bool:
	for u in units:
		if u != skip and area.intersects(u.claim):
			return false
	return true


## Nearest tile to `around` where this kind of unit can stand without touching anything, and where it would
## not park in front of a door. Tiles in `reserved` (screen areas) count as taken. (-1, -1) if there is none.
func free_cell(kind: String, around: Vector2i, skip: Unit = null, reserved: Array[Rect2] = [], reach := 14, near_door := false, reachable_from := Vector2i(-1, -1), parked_only := false) -> Vector2i:
	var nav: Nav = navs[kind]
	var clear: Array[Rect2] = []
	if not near_door:
		clear = _roads
	for r in range(0, reach):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for c in ring(around, r):
			if not nav.open(c):
				continue
			var d := Vector2(c - around).length()
			if d >= best_d:
				continue
			var area := nav.box_at(c)
			if not (claims_hit(area, skip).all(func(o): return not o.parked()) if parked_only else area_free(area, skip)) or _hits(area, reserved) or _hits(area, clear):
				continue
			if reachable_from.x >= 0 and not nav.connected(reachable_from, c):
				continue
			best = c
			best_d = d
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## Doors and the first stretch of road from each of them. Nobody parks there on their own.
func _plan_roads() -> void:
	_roads.clear()
	var nav: Nav = navs["harvester"]
	for b in buildings:
		if b.door.x < 0:
			continue
		_roads.append(nav.box_at(b.door))
		if b.kind == "refinery":
			@warning_ignore("integer_division")
			var out := _open_near(nav, Vector2i(size / 2, size / 2))
			for c in nav.path(b.door, out).slice(0, 18):
				_roads.append(nav.box_at(c))


static func _hits(area: Rect2, others: Array[Rect2]) -> bool:
	for o in others:
		if area.intersects(o):
			return true
	return false


static func ring(c: Vector2i, r: int) -> Array[Vector2i]:
	if r == 0:
		return [c]
	var found: Array[Vector2i] = []
	for i in range(-r, r):
		found.append(c + Vector2i(i, -r))
		found.append(c + Vector2i(r, i))
		found.append(c + Vector2i(-i, r))
		found.append(c + Vector2i(-r, -i))
	return found


func send(u: Unit, to: Vector2i) -> void:
	if u.planted > 0.0:
		return
	u.goal = to
	u.hold = 0.0
	u.tries = 0
	u.stuck = 0.0
	u.path = navs[u.kind].path(u.next, to)


## Sends a group; everyone gets a place of their own near the target.
func order_move(group: Array[Unit], to: Vector2i, hunt := false) -> void:
	var up := 0
	for u in group:                       # aircraft hover beside each other over the place
		if u is Aircraft:
			u.fly_to(Iso.center(to) + (Vector2.from_angle(up * 2.4) * Aircraft.ROOM * sqrt(up)))
			if hunt and u.armed():
				u.order = Unit.Order.HUNT
			up += 1
	if up > 0:
		group = group.filter(func(u): return not u is Aircraft)
	var places: Array[Rect2] = []
	var sorted := group.duplicate()
	var on := Iso.center(to)
	sorted.sort_custom(func(a, b): return a.pos.distance_squared_to(on) < b.pos.distance_squared_to(on))
	for u: Unit in sorted:
		if u.planted > 0.0:
			continue
		var spot := _group_spot(u, to, sorted, places)
		if spot.x < 0:
			continue
		places.append(navs[u.kind].box_at(spot))
		_leave_door(u)
		u.plan = {}
		u.target = null
		u.order = Unit.Order.HUNT if hunt and u.armed() else Unit.Order.MOVE
		u.hunt_goal = spot
		u.fuss = 0
		send(u, spot)


func _group_spot(u: Unit, to: Vector2i, group: Array, places: Array[Rect2]) -> Vector2i:
	var nav: Nav = navs[u.kind]
	for r in range(0, 16):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for c in ring(to, r):
			if not nav.open(c):
				continue
			var d := Vector2(c - to).length() + 0.01 * Iso.center(c).distance_to(u.pos)
			if d >= best_d:
				continue
			var area := nav.box_at(c)
			if _hits(area, places) or not claims_hit(area).all(func(o): return o in group or not o.parked()):
				continue
			best = c
			best_d = d
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func order_attack(group: Array[Unit], what: RefCounted) -> void:
	for u in group:
		if not u.armed():
			continue
		if not can_hit(u.def, what):
			if u.def.weapon == "gas":            # drives along and looks for something it can turn
				order_move([u] as Array[Unit], Vector2i(what.middle().floor()), true)
			continue
		if u is Aircraft:
			u.attack(what)
			continue
		u.plan = {}
		u.order = Unit.Order.ATTACK
		u.target = what
		u.think = 0.0
		u.path.clear()


func order_stop(group: Array[Unit]) -> void:
	for u in group:
		if u is Aircraft:
			u.halt()
			continue
		_leave_door(u)
		u.plan = {}
		u.path.clear()
		u.goal = u.next
		u.order = Unit.Order.IDLE
		u.target = null


func order_harvest(group: Array[Unit], at: Vector2i) -> void:
	for u in group:
		if u.kind == "harvester":
			_leave_door(u)
			u.order = Unit.Order.HARVEST
			u.job = "seek"
			u.path.clear()
			var c := find_ember(u, at)
			if c.x >= 0:
				send(u, c)
				u.job = "go"


func order_unload(group: Array[Unit], b: Building) -> void:
	for u in group:
		if u.kind == "harvester" and u.cargo > 0:
			_leave_door(u)
			u.order = Unit.Order.HARVEST
			u.path.clear()
			_queue_at(u, b)


## Back to the pads of this airfield, or of another one if it is full.
func order_land(group: Array[Unit], b: Building) -> void:
	for u in group:
		if u is Aircraft and u.state != Aircraft.State.PAD:
			u._drop_plans()
			u.escort = null
			if u.home == null and b.pads.has(null):
				u.home = b
				u.pad = b.pads.find(null)
				b.pads[u.pad] = u
			u.no_pad = 0.0
			u.go_home()


## The picture follows the unit softly. The claim covers both, so the picture has its place for itself.
func _follow(u: Unit, dt: float) -> void:
	u.before = u.shown
	if u.shown == u.pos:
		if not u.moving():
			u.speed = 0.0
		return
	u.shown = u.shown.lerp(u.pos, 1.0 - exp(-dt / LAG))
	if u.shown.distance_to(u.pos) < 0.004:
		u.shown = u.pos
	var nav: Nav = navs[u.kind]
	var near := nav.box_at(u.next)
	if u.moving():
		near = near.merge(Rect2(nav.box.position + Iso.to_screen(u.pos), nav.box.size))
	u.claim = near.merge(Rect2(nav.box.position + Iso.to_screen(u.shown), nav.box.size))


## How fast it may still be so that it comes to rest, or takes the next corner, in time.
func _pace(u: Unit, top: float, left: float) -> float:
	var out := 0.0
	if not u.path.is_empty():
		if u.jam < 0 and left < 0.5:
			var nav: Nav = navs[u.kind]
			u.jam = 0 if claims_hit(nav.box_at(u.next).merge(nav.box_at(u.path[0])), u).is_empty() else 1
		if u.jam < 1:
			var bend := absf(angle_difference(Vector2(u.next - u.cell).angle(), Vector2(u.path[0] - u.next).angle()))
			out = top * (1.0 if bend < 0.1 else 0.85 if bend < 0.9 else 0.5 if bend < 1.7 else 0.15)
	return minf(top, maxf(0.3, sqrt(out * out + 2.0 * u.def.get("brake", BRAKE) * left)))


func _step(u: Unit, dt: float) -> void:
	if u.planted > 0.0:
		return
	if u.path.is_empty() and not u.moving():
		# the way ended early because of a crowd: try again from here
		if u.cell != u.goal and u.order in [Unit.Order.MOVE, Unit.Order.HARVEST]:
			u.hold -= dt
			u.stuck += dt
			if u.stuck > u.patience and u.hold <= 0.0:
				u.stuck = 0.0
				u.tries += 1
				if u.tries > 24 or not navs[u.kind].open(u.goal):
					u.goal = u.cell
				else:
					u.path = navs[u.kind].path(u.cell, u.goal)
		return
	if not u.moving():
		var to := u.path[0]
		var nav: Nav = navs[u.kind]
		if not nav.open(to) or maxi(absi(to.x - u.cell.x), absi(to.y - u.cell.y)) != 1:
			if nav.open(u.goal) or u.tries < 3:
				u.tries += 1
				u.path = nav.path(u.cell, u.goal)
			else:
				u.path.clear()
			return
		if not _turn(u, Vector2(to - u.cell).angle(), dt):
			u.speed = 0.0
			return
		# the picture may still trail behind the last corner
		var area := nav.box_at(u.cell).merge(nav.box_at(to)).merge(Rect2(nav.box.position + Iso.to_screen(u.shown), nav.box.size))
		var hit := claims_hit(area, u)
		if not hit.is_empty():
			u.speed = 0.0
			_blocked(u, hit, dt)
			return
		u.path.remove_at(0)
		u.jam = -1
		u.next = to
		u.claim = area
		u.stuck = 0.0
	var goal := Iso.center(u.next)
	var speed: float = u.def.speed
	var on := terrain[u.next.y][u.next.x]
	if on == "s" and not u.def.foot:
		speed *= u.trait_of("sand_factor", 0.85)
	if u.slowed > 0.0:
		speed *= 1.0 - u.slow_by
	_turn(u, (goal - u.pos).angle(), dt)
	var left := u.pos.distance_to(goal)
	var pace := _pace(u, speed, left)
	u.speed = pace if u.speed > pace else minf(pace, u.speed + u.def.get("pull", PULL) * dt)
	var go := minf(u.speed * dt + u.over, left)
	u.over = clampf(u.speed * dt + u.over - go, 0.0, 0.1)
	u.walked += go
	u.pos = u.pos.move_toward(goal, go)
	if left - go < 0.001:
		u.pos = goal
		u.cell = u.next
		u.claim = navs[u.kind].box_at(u.cell)
	else:
		var b: Rect2 = navs[u.kind].box
		u.claim = Rect2(b.position + Iso.to_screen(u.pos), b.size).merge(navs[u.kind].box_at(u.next))


## Turns the hull; true once it points close enough to drive.
func _turn(u: Unit, angle: float, dt: float) -> bool:
	var off := angle_difference(u.facing, angle)
	u.facing = wrapf(u.facing + clampf(off, -u.def.turn * dt, u.def.turn * dt), -PI, PI)
	if not u.def.turret and (u.target == null or not u.target.alive):
		u.aim = u.facing
	return absf(off) < 0.5 or u.def.foot


func _blocked(u: Unit, hit: Array[Unit], dt: float) -> void:
	u.stuck += dt
	if u.stuck < u.patience:
		return
	u.stuck = 0.0
	u.patience = rng.randf_range(0.25, 0.8)
	u.tries += 1
	u.fuss += 1
	var nav: Nav = navs[u.kind]
	# standing on our goal, or close to it in a crowd: this is as far as it goes
	var crowd := claims_hit(nav.box_at(u.goal), u)
	if crowd.any(func(o): return o.parked()):
		var spot := free_cell(u.kind, u.wish, u, [], 10, false, u.cell, true)
		var here := Vector2(u.cell - u.wish).length()
		if u.job != "dock" and spot.x >= 0 and here <= Vector2(spot - u.wish).length() + 0.5:
			u.path.clear()
			u.goal = u.cell
			return
		if u.job != "dock" and spot.x >= 0:
			var wish := u.wish
			u.goal = spot
			u.wish = wish
			u.path = nav.path(u.cell, spot)
	# go around everyone who is not under way right now, if that is not much longer
	var avoid: Array[Vector2i] = []
	for o in units:
		if o != u and (not o.moving() or o in hit) and o.pos.distance_to(u.pos) < 9.0:
			avoid.append_array(nav.tiles_touching([o.claim], o.claim))
	var p := nav.path(u.cell, u.goal, avoid)
	for i in 5:
		var tight := _tight_step(u, nav, p)
		if tight.x < 0:
			break
		avoid.append(tight)
		p = nav.path(u.cell, u.goal, avoid)
	var whole := not p.is_empty() and p[-1] == u.goal
	if whole and p.size() <= u.path.size() + 5:
		u.path = p
		return
	# someone who only stepped aside for others need not insist
	if u.order == Unit.Order.IDLE and u.tries > 3:
		u.path.clear()
		u.goal = u.cell
		return
	# otherwise ask friends to step aside and give them time to do it
	var asked := false
	if u.tries % 4 != 0:
		for o in hit:
			if o.side == u.side and _can_step_aside(o) and (o.order != Unit.Order.HARVEST or u.order == Unit.Order.HARVEST) and not (o.job == "dock" and u.job == "go"):
				asked = _make_way(o, u) or asked
	if asked:
		u.patience = 1.3
		if u.hold <= 0.0 and (u.path.is_empty() or u.path[-1] != u.goal):
			u.path = nav.path(u.cell, u.goal)
	elif whole and (p.size() <= u.path.size() * 1.5 + 8 or u.tries > 6):        # a long detour only when waiting did not help
		u.path = p
	elif u.path.is_empty() or u.path[-1] != u.goal:
		u.path = nav.path(u.cell, u.goal)
	# a crowd stands around the goal: stopping next to it looks better than circling
	if u.order == Unit.Order.MOVE and (u.tries > 7 or u.fuss > 14) and Vector2(u.cell - u.wish).length() < (6.0 if u.fuss < 25 else 9.0):
		u.path.clear()
		u.goal = u.cell
	if u.tries > 24:
		u.tries = 0


## First tile on the way that is free itself but too close to a parked unit to drive into.
func _tight_step(u: Unit, nav: Nav, way: Array[Vector2i]) -> Vector2i:
	var at := u.cell
	for c in way.slice(0, 8):
		var area := nav.box_at(at).merge(nav.box_at(c))
		for o in units:
			if o != u and not o.moving() and area.intersects(o.claim):
				return c
		at = c
	return Vector2i(-1, -1)


## Shortest way to a tile outside the lane that can be driven right now without touching anyone.
func _way_clear_of(o: Unit, lane: Array[Rect2], around: Array[Unit]) -> Array[Vector2i]:
	var nav: Nav = navs[o.kind]
	var came := {o.cell: o.cell}
	var line: Array[Vector2i] = [o.cell]
	var i := 0
	while i < line.size() and i < 260:
		var c := line[i]
		i += 1
		var here := nav.box_at(c)
		if c != o.cell and not _hits(here, lane):
			var way: Array[Vector2i] = []
			while c != o.cell:
				way.push_front(c)
				c = came[c]
			return way
		for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
			var to := c + d
			if came.has(to) or not nav.open(to) or not nav.open(Vector2i(to.x, c.y)) or not nav.open(Vector2i(c.x, to.y)):
				continue
			var sweep := here.merge(nav.box_at(to))
			if around.any(func(n): return sweep.intersects(n.claim)):
				continue
			came[to] = c
			line.append(to)
	return []


## Parked, or held up for so long that both would wait for each other forever.
func _can_step_aside(o: Unit) -> bool:
	if o.planted > 0.0 or o.carried or o.held or o.moving() or o.target != null or not (o.parked() or o.tries > 2):
		return false
	return o.job in ["go", "dock", "wait"] if o.order == Unit.Order.HARVEST else true


## Asks a parked friend to step aside; false if there is nowhere to go.
func _make_way(o: Unit, for_unit: Unit, asked: Array[Unit] = []) -> bool:
	var nav: Nav = navs[for_unit.kind]
	var lane: Array[Rect2] = []
	var at := for_unit.cell
	for c in for_unit.path.slice(0, 14):
		lane.append(nav.box_at(at).merge(nav.box_at(c)))
		at = c
	asked.append(o)
	# only a way that is free right now helps; a wish that needs others to move first ends in gridlock
	var around: Array[Unit] = []
	for n in units:
		if n != o and n.pos.distance_to(o.pos) < 12.0:
			around.append(n)
	var way := _way_clear_of(o, lane, around)
	if not way.is_empty():
		o.path = way
		o.tries = 0
		o.hold = 4.0
		if not o.order in [Unit.Order.MOVE, Unit.Order.HARVEST] or o.cell == o.goal:
			o.goal = way[-1]        # otherwise it steps aside and then goes on to its own goal
		return true
	var first := asked[0] == o
	if first and for_unit.tries > 4 and _back_off(o, for_unit, lane):
		return true
	# boxed in: the neighbours have to go first
	if asked.size() < 6:
		around.sort_custom(func(x, y): return x.pos.distance_squared_to(o.pos) < y.pos.distance_squared_to(o.pos))
		for n in around.slice(0, 5):
			if n != for_unit and not n in asked and n.side == o.side and _can_step_aside(n) and _make_way(n, for_unit, asked):
				return true
	return first and _back_off(o, for_unit, lane)


## The one who asks is itself in the way: it backs off, then the other drives out.
func _back_off(o: Unit, for_unit: Unit, lane: Array[Rect2]) -> bool:
	if for_unit.moving():
		return false
	var around: Array[Unit] = []
	var others: Array[Unit] = []
	for n in units:
		if n == o or n == for_unit:
			continue
		if n.pos.distance_to(o.pos) < 12.0:
			around.append(n)
		if n.pos.distance_to(for_unit.pos) < 12.0:
			others.append(n)
	others.append(o)
	var way := _way_clear_of(o, lane, around)
	if way.is_empty():
		return false
	var nav: Nav = navs[o.kind]
	var out: Array[Rect2] = [nav.box_at(o.cell)]
	var at := o.cell
	for c in way:
		out.append(nav.box_at(at).merge(nav.box_at(c)))
		at = c
	var back := _way_clear_of(for_unit, out, others)
	if back.is_empty():
		return false
	for_unit.path = back
	for_unit.hold = 5.0
	o.path = way
	o.tries = 0
	o.patience = 1.5
	o.hold = 4.0
	if not o.order in [Unit.Order.MOVE, Unit.Order.HARVEST] or o.cell == o.goal:
		o.goal = way[-1]
	return true


# ---------------------------------------------------------------- buildings

func tile_buildable(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size and c.y < size and map.build[c.y][c.x] == "1"


## Empty text if the building may stand here, otherwise the reason in plain words.
## Every house may build up to five tiles from its base, on bare rock too, and anywhere along its own concrete.
## With `reach` false that concrete does not count: the computer looks for places near its buildings.
func why_not(kind: String, side: Side, cell: Vector2i, thorough := true, reach := true) -> String:
	if Catalog.SLABS.has(kind):
		return _why_no_slab(kind, side, cell)
	var foot: Vector2i = Catalog.BUILDINGS[kind].foot
	for y in foot.y:
		for x in foot.x:
			var c := cell + Vector2i(x, y)
			if not tile_buildable(c):
				return "Build on solid rock"
			if spires.has(c):
				return "A rock needle is in the way"
			if wreckage.has(c):
				return "A wreck is in the way"
	var me := Rect2i(cell, foot)
	var near := false
	for b in buildings:
		if b.rect().grow(1).intersects(me):
			return "Too close to %s" % b.def.name
		if b.side == side and b.rect().grow(5).intersects(me):
			near = true
	if not near and not (reach and _touches_base(side, me)) and buildings.any(func(b): return b.side == side):
		return "Too far from your base"
	var at := Iso.to_screen(Vector2(cell))
	var strips := _moved(Art.outline(side.house, kind), at)
	var bounds := Art.bounds(strips)
	for b in buildings:
		if b.bounds.intersects(bounds) and _strips_touch(strips, b.strips):
			return "Would cover %s" % b.def.name if b.middle().x + b.middle().y < Vector2(me.get_center()).x + Vector2(me.get_center()).y else "Would be hidden by %s" % b.def.name
		if b.door.x >= 0 and _hits((navs["harvester"] as Nav).box_at(b.door), strips):
			return "Would block the door of %s" % b.def.name
	for c: Vector2i in spires:
		if _hits(spire_rect(c), strips):
			return "A rock needle is in the way"
	for p in props:
		if not p.flat and p.bounds.intersects(bounds) and _strips_touch(strips, p.strips):
			return "A wreck is in the way"
	if not thorough:
		return ""
	var problem := _access_problem(kind, side, strips, bounds, me)
	if problem != "":
		return problem
	for u in units:
		if u.claim.intersects(bounds) and _hits(u.claim, strips):
			return "Units are in the way"
	return ""


## Asks parked friends to leave a building site.
func clear_site(side: Side, kind: String, cell: Vector2i) -> void:
	var area: Array[Rect2] = [Art.bounds(_moved(Art.outline(side.house, kind), Iso.to_screen(Vector2(cell))))]
	for u in claims_hit(area[0]):
		if u.side == side and u.parked() and u.order != Unit.Order.HARVEST:
			var to := free_cell(u.kind, u.cell, u, area, 14, false, u.cell)
			if to.x >= 0:
				u.order = Unit.Order.MOVE
				send(u, to)


## Concrete may lie under units but not on tiles in use, and has to touch the base edge to edge.
func _why_no_slab(kind: String, side: Side, cell: Vector2i) -> String:
	var me := Rect2i(cell, Catalog.SLABS[kind].foot)
	var fresh := false
	for y in range(me.position.y, me.end.y):
		for x in range(me.position.x, me.end.x):
			var c := Vector2i(x, y)
			if not tile_buildable(c):
				return "Concrete needs solid rock"
			if spires.has(c):
				return "A rock needle is in the way"
			if wreckage.has(c):
				return "A wreck is in the way"
			if taken.has(c):
				return "%s is in the way" % taken[c].def.name
			if concrete.has(c) and concrete[c] != side:
				return "Another house has paved this"
			fresh = fresh or not concrete.has(c)
	if not fresh:
		return "Already paved"
	for c in edge_of(me):
		if concrete.get(c) == side or (taken.has(c) and taken[c].side == side):
			return ""
	for c: Vector2i in tiles_of(me):
		if concrete.get(c) == side:
			return ""
	return "Concrete must touch your base"


static func tiles_of(r: Rect2i) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			list.append(Vector2i(x, y))
	return list


## Tiles that share an edge with the rectangle.
static func edge_of(r: Rect2i) -> Array[Vector2i]:
	var list: Array[Vector2i] = []
	for x in range(r.position.x, r.end.x):
		list.append(Vector2i(x, r.position.y - 1))
		list.append(Vector2i(x, r.end.y))
	for y in range(r.position.y, r.end.y):
		list.append(Vector2i(r.position.x - 1, y))
		list.append(Vector2i(r.end.x, y))
	return list


## On or beside own concrete, or across one free street tile from an own building.
func _touches_base(side: Side, me: Rect2i) -> bool:
	for c in tiles_of(me) + edge_of(me):
		if concrete.get(c) == side:
			return true
	return buildings.any(func(b): return b.side == side and (b.rect().grow_individual(2, 0, 2, 0).intersects(me) or b.rect().grow_individual(0, 2, 0, 2).intersects(me)))


## Tiles that must be paved for full health. The row in front of a gate does not count.
static func core_of(kind: String, cell: Vector2i) -> Rect2i:
	var d: Dictionary = Catalog.BUILDINGS[kind]
	return Rect2i(cell, d.foot - Vector2i(0, d.get("exit_rows", 0)))


## Share of the core that lies on own concrete, 0 to 1.
func coverage(kind: String, side: Side, cell: Vector2i) -> float:
	if not Catalog.paves(side.house):
		return 1.0
	var core := tiles_of(core_of(kind, cell))
	return core.filter(func(c): return concrete.get(c) == side).size() / float(core.size())


static func starting_health(full: float, covered: float) -> float:
	return roundf(full * (Catalog.BARE_HEALTH + (1.0 - Catalog.BARE_HEALTH) * covered))


func _pave(side: Side, r: Rect2i) -> void:
	for c in tiles_of(r):
		concrete[c] = side
	paved.emit()


## Checks that harvesters can still reach every door and the open desert.
func _access_problem(kind: String, side: Side, strips: Array[Rect2], bounds: Rect2, me: Rect2i) -> String:
	var nav: Nav = navs["harvester"]
	@warning_ignore("integer_division")
	var out := _open_near(nav, Vector2i(size / 2, size / 2) + (me.position - Vector2i(size / 2, size / 2)) / 3)
	var before := {}
	for b in buildings:
		if b.door.x >= 0 and b.rect().grow(16).intersects(me):       # the others are too far away to notice
			before[b] = nav.path(b.door, out).size()
	var shut := nav.tiles_touching(strips, bounds)
	for c in tiles_of(Art.solid(side.house, kind, me.position)):
		shut.append(c)
	nav.close(shut)
	var problem := ""
	if not nav.open(out):
		out = _open_near(nav, out)
	if kind in ["refinery", "works", "barracks"]:
		var door := _find_door(Art.solid(side.house, kind, me.position))
		if door.x < 0 or not nav.connected(door, out):
			problem = "No room in front of the door"
		elif nav.path(door, out).size() > _fair_way(door, out, side.human or side.roomy):
			problem = "The way to the door is too long"
	if problem == "":
		for b in buildings:
			if not before.has(b):
				continue
			var way := nav.path(b.door, out).size()
			if not nav.connected(b.door, out) or way > maxi(_fair_way(b.door, out, side.human or side.roomy), before[b] + 2):
				problem = "Would block the way to %s" % b.def.name
				break
	nav.reopen(shut)
	return problem


## Longest road to a door that is still allowed. The computer keeps its base tidier than people have to.
func _fair_way(a: Vector2i, b: Vector2i, human: bool) -> int:
	var straight := maxi(absi(a.x - b.x), absi(a.y - b.y))
	return int(straight * 1.7) + 6 if human else int(straight * 1.35) + 4


func _open_near(nav: Nav, c: Vector2i) -> Vector2i:
	for r in 8:
		for q in ring(c, r):
			if nav.open(q):
				return q
	return c


## The door is on the lower left side: the first tile straight out from the middle where a harvester fits.
func _find_door(r: Rect2i) -> Vector2i:
	var nav: Nav = navs["harvester"]
	@warning_ignore("integer_division")
	var mid := r.position.x + r.size.x / 2
	for out in range(0, 4):
		var below := Vector2i(mid, r.end.y + out)
		if below.y >= size or terrain[below.y][below.x] == "c":
			break                    # not down in the sand below a cliff
		for side_step in [0, -1, 1]:
			var c := Vector2i(mid + side_step, r.end.y + out)
			if nav.open(c):
				return c
	return Vector2i(-1, -1)


static func _moved(strips: Array[Rect2], by: Vector2) -> Array[Rect2]:
	var m: Array[Rect2] = []
	for s in strips:
		m.append(Rect2(s.position + by, s.size))
	return m


static func _strips_touch(a: Array[Rect2], b: Array[Rect2]) -> bool:
	for s in a:
		for t in b:
			if s.intersects(t):
				return true
	return false


func add_building(kind: String, side: Side, cell: Vector2i) -> Building:
	var b := Building.new()
	b.id = id()
	b.kind = kind
	b.side = side
	b.def = Catalog.BUILDINGS[kind]
	b.cell = cell
	b.full = Catalog.full_health(side.house, kind)
	b.hp = starting_health(b.full, coverage(kind, side, cell))
	b.strips = _moved(Art.outline(side.house, kind), Iso.to_screen(Vector2(cell)))
	b.bounds = Art.bounds(b.strips)
	var own: Array[Vector2i] = []
	for c in tiles_of(b.solid()):
		own.append(c)
		taken[c] = b
	for k: String in navs:
		var shut: Array[Vector2i] = navs[k].tiles_touching(b.strips, b.bounds)
		for c in own:
			if not shut.has(c):
				shut.append(c)
		navs[k].close(shut)
		b.blocked[k] = shut
	if kind == "airfield":
		b.pads = [null, null, null, null]
	if kind in ["yard", "refinery", "works", "barracks"]:
		b.door = _find_door(b.solid())
	buildings.append(b)
	_plan_roads()
	_count_power(side)
	side.stats.built += 1
	building_added.emit(b)
	if kind == "refinery" and time > 0.0:
		var spot := free_cell("harvester", b.door, null, [], 12, true)
		if spot.x >= 0:
			add_unit("harvester", side, spot)
	return b


func remove_building(b: Building, sold := false) -> void:
	b.alive = false
	buildings.erase(b)
	for k: String in navs:
		navs[k].reopen(b.blocked[k])
	for y in b.def.foot.y:
		for x in b.def.foot.x:
			taken.erase(b.cell + Vector2i(x, y))
	_plan_roads()
	for u in units:
		if u.refinery == b:
			u.refinery = null
			if u.job in ["wait", "dock", "unload"]:
				u.job = "seek"
				u.path.clear()
	_count_power(b.side)
	building_removed.emit(b, sold)


func sell(b: Building) -> void:
	b.side.credits += b.def.cost * 0.5 * b.hp / b.max_hp()
	remove_building(b, true)


func _count_power(side: Side) -> void:
	var made := 0.0
	side.used = 0
	for b in buildings:
		if b.side == side:
			if b.def.power > 0:
				if b.dark <= 0.0:
					made += b.def.power * b.hp / b.max_hp()       # damaged plants give less
			else:
				side.used -= b.def.power
	side.made = roundi(made)


func has(side: Side, kind: String) -> bool:
	return buildings.any(func(b): return b.side == side and b.kind == kind)


func missing(side: Side, kind: String) -> Array[String]:
	var list: Array[String] = []
	for n: String in Catalog.info(kind, side.house).needs:
		if not (side.level >= Catalog.LEVELS[n].level if Catalog.LEVELS.has(n) else has(side, n)):
			list.append(n)
	return list


# ---------------------------------------------------------------- production

## Units this side can order here. Nobody needs a thumper where there are no worms.
func unit_menu(side: Side) -> Array[String]:
	var list: Array[String] = []
	for kind: String in Catalog.units(side.house):
		if not worms.is_empty() or not Catalog.units(side.house)[kind].traits.has("calls_worm"):
			list.append(kind)
	return list


func start(side: Side, kind: String) -> bool:
	if not Catalog.by_yard(kind) and not kind in unit_menu(side):
		return false
	if not missing(side, kind).is_empty():
		return false
	if Catalog.SLABS.has(kind) and not Catalog.paves(side.house) or Catalog.LEVELS.has(kind) and side.level >= Catalog.LEVELS[kind].level:
		return false
	if not Catalog.by_yard(kind) and Catalog.units(side.house)[kind].traits.has("hero") and (side.count(kind) > 0 or heroes.why_not_train(side, kind) != ""):
		return false
	var line: Array = side.lines[side.line_of(kind)]
	if Catalog.by_yard(kind):
		if not line.is_empty():
			return false
	elif line.size() >= 12:
		return false
	line.append({kind = kind, paid = 0.0, progress = 0.0, ready = false, waiting = false})
	return true


func cancel(side: Side, kind: String) -> void:
	var line: Array = side.lines[side.line_of(kind)]
	for i in range(line.size() - 1, -1, -1):
		if line[i].kind == kind:
			side.credits += line[i].paid
			line.remove_at(i)
			return


## Puts down what the yard has finished: concrete or a building.
func place(side: Side, cell: Vector2i) -> bool:
	var line: Array = side.lines["yard"]
	if line.is_empty() or not line[0].ready or why_not(line[0].kind, side, cell) != "":
		return false
	var job: Dictionary = line.pop_front()
	if Catalog.SLABS.has(job.kind):
		_pave(side, Rect2i(cell, Catalog.SLABS[job.kind].foot))
	else:
		add_building(job.kind, side, cell)
	return true


func _produce(side: Side, dt: float) -> void:
	for from: String in side.lines:
		var line: Array = side.lines[from]
		if line.is_empty():
			continue
		var makers := buildings.filter(func(b): return b.side == side and b.kind == from)
		if makers.is_empty():
			for j in line:
				side.credits += j.paid
			line.clear()
			continue
		makers = makers.filter(func(b): return b.stopped <= 0.0)
		if makers.is_empty():                # a Face Dancer was here
			continue
		var job: Dictionary = line[0]
		if job.ready:
			if from != "yard":
				_deliver(side, makers, line)
			continue
		var def := Catalog.info(job.kind, side.house)
		var step: float = dt / def.time * side.speed * (0.5 if side.low_power() else 1.0) * (1.0 + 0.35 * (makers.size() - 1))
		step = minf(step, 1.0 - job.progress)
		var price: float = step * def.cost
		if side.credits < price:
			job.waiting = true
			continue
		job.waiting = false
		side.credits -= price
		job.paid += price
		job.progress += step
		if job.progress >= 0.9999:
			job.ready = true
			if Catalog.LEVELS.has(job.kind):
				side.level = def.level
				line.pop_front()
				notice.emit(side, "Construction Yard is now level %d" % side.level, "say:upgraded")
				upgraded.emit(side)
			elif from == "yard":
				notice.emit(side, "%s ready to place" % def.name, "creditup" if Catalog.SLABS.has(job.kind) else "say:built")


func _deliver(side: Side, makers: Array, line: Array) -> void:
	var kind: String = line[0].kind
	if side.line_of(kind) == "airfield":
		line.pop_front()
		makers.sort_custom(func(a, b): return a.pads.count(null) > b.pads.count(null))
		var field: Building = makers[0]
		var a := add_aircraft(kind, side, field.middle(), field, field.pads.find(null))
		if field.rally.x >= 0:
			order_move([a] as Array[Unit], field.rally)
		notice.emit(side, "%s ready" % a.def.name, "say:unit_ready")
		return
	for b: Building in makers:
		if b.door.x < 0:
			continue
		var spot := b.door if navs[kind].open(b.door) else free_cell(kind, b.door, null, [], 4, true)
		if spot.x < 0:
			continue
		var area: Rect2 = navs[kind].box_at(spot)
		var hit := claims_hit(area)
		if hit.is_empty():
			line.pop_front()
			var u := add_unit(kind, side, spot)
			u.facing = PI / 2.0
			u.aim = u.facing
			if kind != "harvester":
				var to := b.rally if b.rally.x >= 0 else b.door + Vector2i(0, 4)
				var place_at := free_cell(kind, to, u, [], 16, false, spot)
				if place_at.x >= 0:
					u.order = Unit.Order.MOVE
					send(u, place_at)
			notice.emit(side, "%s ready" % u.def.name, "say:harvester_ready" if kind == "harvester" else "say:unit_ready")
			return
		for o in hit:
			if o.side == side and o.parked() and o.order != Unit.Order.HARVEST:
				var away := free_cell(o.kind, spot, o, [area], 12, false, o.cell)
				if away.x >= 0:
					send(o, away)


# ---------------------------------------------------------------- harvesting

func find_ember(u: Unit, near: Vector2i) -> Vector2i:
	var nav: Nav = navs["harvester"]
	var others: Array[Rect2] = []
	for o in units:
		if o != u and o.kind == "harvester" and o.job in ["go", "fill"]:
			others.append(nav.box_at(o.goal))
	# spread out over the tiles it can drive on, so the nearest field is the one that is quickest to reach
	var best := Vector2i(-1, -1)
	var best_d := INF
	var seen := {near: true}
	var rim: Array[Vector2i] = [near]
	var steps := 0
	while not rim.is_empty() and steps < best_d + 2.0:
		var after: Array[Vector2i] = []
		for c in rim:
			if ember.get(c, 0.0) > 0.0 and nav.open(c):
				var d := steps + Vector2(c - near).length() * 0.1 - minf(ember[c], 40.0) * 0.03
				if d < best_d and not _hits(nav.box_at(c), others) and not claims_hit(nav.box_at(c), u).any(func(o): return o.parked()):
					best = c
					best_d = d
			for x in [-1, 0, 1]:
				for y in [-1, 0, 1]:
					var n := c + Vector2i(x, y)
					if not seen.has(n) and nav.open(n) and (x == 0 or y == 0 or (nav.open(c + Vector2i(x, 0)) and nav.open(c + Vector2i(0, y)))):
						seen[n] = true
						after.append(n)
		rim = after
		steps += 1
	return best


func _queue_at(u: Unit, b: Building) -> void:
	u.refinery = b
	if not b.line.has(u) and b.visitor != u:
		b.line.append(u)
	u.job = "wait"


func _leave_door(u: Unit) -> void:
	if u.refinery:
		u.refinery.line.erase(u)
		if u.refinery.visitor == u:
			u.refinery.visitor = null
		u.refinery = null
	if u.kind == "harvester":
		u.job = "seek"


func _harvest(u: Unit, dt: float) -> void:
	match u.job:
		"seek":
			u.think -= dt
			if u.think > 0.0 or u.moving():
				return
			u.think = 1.0
			if u.cargo >= Catalog.FULL_LOAD:
				u.job = "return"
				return
			var c := find_ember(u, u.cell)
			if c.x >= 0:
				send(u, c)
				u.job = "go"
			elif u.cargo > 0.0:
				u.job = "return"
		"flee":
			if u.parked():
				u.think -= dt
				if u.think <= 0.0 and (u.think < -25.0 or not worms.any(func(w): return w.visible() and w.pos.distance_to(u.pos) < 16.0)):
					u.job = "return" if u.cargo > 50.0 else "seek"
		"go":
			if u.parked():
				u.job = "fill" if _ember_near(u.cell) != Vector2i(-1, -1) else "seek"
		"fill":
			var from := _ember_near(u.cell)
			if u.cargo >= Catalog.FULL_LOAD:
				u.job = "return"
			elif from.x < 0:
				u.job = "seek"
				u.think = 0.0
			else:
				var take := minf(minf(Catalog.FILL_PER_SECOND * dt, ember[from]), Catalog.FULL_LOAD - u.cargo)
				var was := int(ember[from] / 5.0)
				ember[from] -= take
				u.cargo += take
				if int(ember[from] / 5.0) != was or ember[from] <= 0.01:
					ember_changed[from] = true
				if ember[from] <= 0.01:
					ember.erase(from)
		"return":
			var best: Building = null
			var best_d := INF
			for b in buildings:
				if b.kind == "refinery" and b.side == u.side and b.door.x >= 0:
					var d := b.distance_to(u.pos) + 14.0 * (b.line.size() + (1 if b.visitor else 0))
					if d < best_d:
						best = b
						best_d = d
			if best:
				_queue_at(u, best)
		"wait":
			# waits out in the field until the door is free, so nobody queues up in the base
			if u.refinery and u.refinery.visitor == null and u.refinery.line.front() == u:
				u.refinery.line.pop_front()
				u.refinery.visitor = u
				u.job = "dock"
				u.docking = 0.0
				u.cleared = 0
				send(u, u.refinery.door)
		"dock":
			if not u.moving():
				u.docking += dt
			if u.docking > 7.0:
				u.docking = 0.0
				_clear_lane(u)
			if u.parked():
				if u.cell == u.refinery.door:
					u.job = "unload"
				else:
					u.think -= dt
					if u.think <= 0.0 and u.hold <= 0.0:
						u.think = 0.7
						for o in claims_hit(navs["harvester"].box_at(u.refinery.door), u):
							if o.side == u.side and o.parked():
								_make_way(o, u)
						send(u, u.refinery.door)
		"unload":
			var out := minf(Catalog.UNLOAD_PER_SECOND * dt, u.cargo)
			u.cargo -= out
			var gain := out * Catalog.CREDITS_PER_EMBER * u.side.income
			u.side.credits += gain
			u.side.stats.mined += gain
			_turn(u, -PI / 2.0, dt)
			if u.cargo <= 0.001:
				u.cargo = 0.0
				var b := u.refinery
				u.job = "seek"
				u.think = 0.0
				u.refinery = null
				b.visitor = null


## Stepping aside was not enough: whoever stands on the way to the door is sent away for good,
## and the second time the harvester backs off as well so that they can get out.
func _clear_lane(u: Unit) -> void:
	var nav: Nav = navs["harvester"]
	var door: Vector2i = u.refinery.door
	var lane: Array[Rect2] = [nav.box_at(door)]
	var at := u.cell
	for c in nav.path(u.cell, door):
		lane.append(nav.box_at(at).merge(nav.box_at(c)))
		at = c
	for o in units:
		if o.side == u.side and o != u and o.parked() and o.order != Unit.Order.HARVEST and _hits(o.claim, lane):
			var to := free_cell(o.kind, o.cell, o, lane, 14, false, o.cell)
			if to.x >= 0:
				o.order = Unit.Order.MOVE
				send(o, to)
	u.cleared += 1
	if u.cleared % 2:
		return
	var back := free_cell("harvester", u.cell, u, lane, 12, false, u.cell)
	if back.x >= 0:
		send(u, back)
		u.think = 5.0


func _ember_near(c: Vector2i) -> Vector2i:
	if ember.get(c, 0.0) > 0.0:
		return c
	for q in ring(c, 1):
		if ember.get(q, 0.0) > 0.0:
			return q
	return Vector2i(-1, -1)


# ---------------------------------------------------------------- fighting

func _in_reach(from: Vector2, what: RefCounted, reach: float) -> bool:
	return what.distance_to(from) <= reach


## Can this weapon do anything to it? Gas works on vehicles only, a charge on buildings only.
static func can_hit(def: Dictionary, what: RefCounted) -> bool:
	if def.shot == "gas" and what is Aircraft or what is Unit and what.carried:
		return false
	if def.shot == "gas":
		return what is Unit and what.def.armor != "foot" and what.kind != "harvester" and what.immune <= 0.0
	return def.shot != "" and _effect(def.shot, what) > 0.0


## Does this side see the unit? A hidden soldier only shows to those who have someone close to it.
func seen(u: Unit, side: Side) -> bool:
	return u.side == side or (not u.hides() or u.seen_by.has(side)) and sight.sees(side, u.cell)


## Does this side take a Face Dancer for one of its own?
func fooled(u: Unit, side: Side) -> bool:
	return not u.guise.is_empty() and u.guise.side == side


## How far a unit's weapon reaches. Blades have to get past the body of whatever they hit.
static func reach_of(def: Dictionary, what: RefCounted) -> float:
	if def.shot != "blade" or what == null:
		return def.reach
	return def.reach + (0.9 if what is Building else 0.75 if what.def.foot else 1.35)


func _look_around() -> void:
	for u in units:
		if not u.def.traits.has("hidden_beyond"):
			continue
		var far: float = u.def.traits.hidden_beyond
		u.seen_by.clear()
		for o in units:
			if o.side != u.side and not u.seen_by.has(o.side) and o.pos.distance_squared_to(u.pos) < far * far:
				u.seen_by[o.side] = true
		for b in buildings:
			if b.side != u.side and not u.seen_by.has(b.side) and b.distance_to(u.pos) < far:
				u.seen_by[b.side] = true


## `def` belongs to the one who looks; without it everything counts.
func _nearest_enemy(side: Side, from: Vector2, reach: float, with_buildings := true, def := {}) -> RefCounted:
	var best: RefCounted = null
	var best_d := reach
	for u in units:
		if u.side != side and not u.carried:
			var d := u.pos.distance_to(from) + (0.0 if u.armed() else 1.5)
			if d < best_d and seen(u, side) and not fooled(u, side) and (def.is_empty() or can_hit(def, u)):
				best = u
				best_d = d
	if not air.is_empty() and not def.is_empty():      # aircraft count within range only: nobody runs after them on foot
		for a in air:
			if a.side != side and can_hit(def, a) and a.pos.distance_to(from) <= def.reach and seen(a, side):
				var d := a.pos.distance_to(from) + (0.0 if a.armed() else 1.5) + (0.0 if _effect(def.shot, a) >= 0.5 else 2.5)
				if d < best_d:
					best = a
					best_d = d
	if best == null and with_buildings and def.get("shot", "") != "gas":
		for b in buildings:
			if b.side != side and sight.knows(side, b):
				var d := b.distance_to(from) + (0.0 if b.kind == "rocket_post" else 0.5)
				if d < best_d:
					best = b
					best_d = d
	return best


func _fight(u: Unit, dt: float) -> void:
	u.reload = maxf(0.0, u.reload - dt)
	u.fired += dt
	if not u.armed() or not u.plan.is_empty():
		return
	if not u.guise.is_empty() and u.order != Unit.Order.ATTACK:      # holds still: a shot would give the disguise away
		u.target = null
		if u.order != Unit.Order.IDLE and u.parked() and u.cell == u.goal:
			u.order = Unit.Order.IDLE
		return
	if u.target is Aircraft and u.order != Unit.Order.ATTACK and not _in_reach(u.pos, u.target, reach_of(u.def, u.target)):
		u.target = null
	if u.target and (not u.target.alive or (u.target is Unit and (u.target.side == u.side or not seen(u.target, u.side) or fooled(u.target, u.side) or not can_hit(u.def, u.target)))):
		var lost := u.target
		u.target = null
		if u.order == Unit.Order.ATTACK:
			u.order = Unit.Order.IDLE
			u.path.clear()
			if sight.on and lost.alive and lost is Unit and lost.side != u.side and not lost.carried and not fooled(lost, u.side):      # out of sight: on to where it was last
				u.order = Unit.Order.HUNT
				u.hunt_goal = lost.cell
	u.think -= dt
	if u.think <= 0.0:
		u.think = 0.4
		match u.order:
			Unit.Order.ATTACK:
				if u.target and not _in_reach(u.pos, u.target, reach_of(u.def, u.target)) and (u.path.is_empty() or Vector2(u.goal).distance_to(u.target.middle()) > u.def.reach + 1.0):
					var to := _firing_spot(u)
					if to != u.goal or u.parked():
						send(u, to)
			Unit.Order.HUNT:
				if u.target == null or not _in_reach(u.pos, u.target, u.def.sight + 1.5):
					u.target = _nearest_enemy(u.side, u.pos, u.def.sight, true, u.def)
				if u.target == null and u.def.weapon == "gas" and _nearest_enemy(u.side, u.pos, u.def.reach):
					u.path.clear()             # nothing here it could turn, so it does not drive into their guns
					u.goal = u.next
				elif u.target == null:
					if u.goal != u.hunt_goal and navs[u.kind].open(u.hunt_goal):
						send(u, u.hunt_goal)
					elif u.parked():
						if Vector2(u.cell - u.hunt_goal).length() < 4.0 or u.tries > 6:
							u.order = Unit.Order.IDLE
						else:
							var t := u.tries + 1
							send(u, u.hunt_goal)
							u.tries = t
				elif not _in_reach(u.pos, u.target, reach_of(u.def, u.target)) and (u.parked() or u.goal == u.hunt_goal):
					send(u, _firing_spot(u))
			Unit.Order.IDLE:
				if u.def.weapon != "charge" and (u.target == null or not _in_reach(u.pos, u.target, reach_of(u.def, u.target))):
					u.target = _nearest_enemy(u.side, u.pos, u.def.reach if u.def.shot != "blade" else 3.5, true, u.def)
					if u.target and u.def.shot == "blade":      # steps up to whoever comes close, then goes back to waiting
						u.order = Unit.Order.HUNT
						u.hunt_goal = u.cell
			Unit.Order.MOVE:
				u.target = _nearest_enemy(u.side, u.pos, u.def.reach, true, u.def) if u.def.weapon != "charge" and (u.def.turret or u.parked()) else null
				if u.parked() and u.cell == u.goal:
					u.order = Unit.Order.IDLE
	if u.target == null:
		if u.def.turret:
			u.aim = _swing(u.aim, u.facing, 3.0 * dt)
		return
	if u.def.weapon == "charge":
		if u.target is Building and _in_reach(u.pos, u.target, CHARGE_REACH):
			u.path.clear()
			u.goal = u.next
			if not u.moving():
				_turn(u, (u.target.middle() - u.pos).angle(), dt)
				u.fuse += dt
				if u.fuse >= FUSE:
					_blow_up(u, u.target)
		else:
			u.fuse = 0.0
		return
	var near := _in_reach(u.pos, u.target, reach_of(u.def, u.target))
	if near and u.order in [Unit.Order.ATTACK, Unit.Order.HUNT]:
		u.path.clear()
	var angle: float = (u.target.middle() - u.pos).angle()
	if u.def.turret:
		u.aim = _swing(u.aim, angle, 4.0 * dt)
	elif u.parked():
		_turn(u, angle, dt)
		u.aim = u.facing
	else:
		return
	if near and u.reload <= 0.0 and absf(angle_difference(u.aim, angle)) < 0.12:
		u.reload = u.def.reload * rng.randf_range(0.92, 1.08)
		u.fired = 0.0
		u.quiet = 0.0
		heroes.unmask(u)
		_shoot(u.side, u.pos, u.target, u.def, 14.0 if u.def.foot else 26.0, 0.25 if u.def.foot else 0.55, u)


## An open tile near the target from which it can be hit.
func _firing_spot(u: Unit) -> Vector2i:
	if u.def.weapon == "charge":
		return _wall_spot(u, u.target)
	var to: Vector2 = u.target.middle()
	var back: Vector2 = (u.pos - to).normalized() * (u.def.reach - 0.8)
	if u.target is Building:
		back += (u.pos - to).normalized() * 1.0
	var c := Vector2i((to + back).floor())
	var spot := free_cell(u.kind, c, u, [], 6)
	return spot if spot.x >= 0 else Vector2i(to.floor())


## The reachable tile closest to a building's walls.
func _wall_spot(u: Unit, b: Building) -> Vector2i:
	var nav: Nav = navs[u.kind]
	var best := Vector2i(b.middle().floor())
	var best_d := INF
	for c in tiles_of(b.rect().grow(4)):
		if not nav.open(c):
			continue
		var d := b.distance_to(Iso.center(c)) + 0.03 * Iso.center(c).distance_to(u.pos)
		if d < best_d and area_free(nav.box_at(c), u) and nav.connected(u.next, c):
			best_d = d
			best = c
	return best


## The saboteur slips in and takes the building, or most of it, with them.
func _blow_up(u: Unit, b: Building) -> void:
	var side := u.side
	u.owner.stats.lost += 1
	_take_away(u)
	hurt(b, u.def.damage * _effect("charge", b), side)


static func _swing(from: float, to: float, by: float) -> float:
	return wrapf(from + clampf(angle_difference(from, to), -by, by), -PI, PI)


func _guard(b: Building, dt: float) -> void:
	if not b.def.has("damage"):
		return
	b.reload = maxf(0.0, b.reload - dt)
	if b.reload > 0.0 or b.side.low_power() or b.age < 1.5:
		return
	b.target = _nearest_enemy(b.side, b.middle(), b.def.reach, false, b.def)
	if b.target:
		b.reload = b.def.reload
		_shoot(b.side, b.middle(), b.target, b.def, 74.0, 0.0)
	else:
		b.reload = 0.3


func _shoot(side: Side, from: Vector2, what: RefCounted, def: Dictionary, height: float, muzzle: float, by: Unit = null) -> void:
	var to: Vector2 = what.middle()
	var dir := (to - from).normalized()
	var speed: float = SHOT_SPEED[def.shot]
	var a := from + dir * muzzle
	var shot := {side = side, from = a, to = to, target = what, damage = def.damage, kind = def.shot, height = height, by = by, shift = Vector2.ZERO, age = 0.0, flight = maxf(0.25 if def.shot == "blade" else 0.05, a.distance_to(to) / speed)}
	if def.shot == "sonic":                  # a wave that runs on to the end of its reach
		shot.to = a + dir * (def.reach + 0.5)
		shot.flight = (def.reach + 0.5) / speed
		shot.merge({hit = {by: true}, wide = def.traits.line_width, share = def.traits.friendly_share})
	elif def.shot == "dart" and def.traits.has("slow_seconds"):
		shot.slow = def.traits.slow_seconds
		shot.slow_by = def.traits.slow_share
	elif def.shot == "gas":
		shot.seconds = def.traits.convert_seconds
		shot.rest = def.traits.immune_seconds
	shot.top = _top_of(what)
	shots.append(shot)
	if by and what.side != side:             # the flash gives away who shoots out of the dark
		sight.flare(what.side, by.pos, 1.5, 2.0)
	fired.emit(a, shot)


## How far above its place on the ground a shot hits something, in pixels.
static func _top_of(what: RefCounted) -> float:
	return what.height() + 10.0 if what is Aircraft else 14.0


func _fly(dt: float) -> void:
	for i in range(shots.size() - 1, -1, -1):
		var s: Dictionary = shots[i]
		s.age += dt
		if not heroes.domes.is_empty():
			var at: Vector2 = s.from.lerp(s.to, minf(s.age / s.flight, 1.0))
			if heroes.stops(s, at):
				shots.remove_at(i)
				s.to = at
				s.top = lerpf(s.height, 24.0, minf(s.age / s.flight, 1.0))
				s.blocked = true
				landed.emit(s)
				continue
		if s.kind == "sonic":
			_wave(s)
			if s.age >= s.flight:
				shots.remove_at(i)
				landed.emit(s)
			continue
		if s.target.alive and s.kind in HOMING:
			s.to = s.target.middle()
			s.top = _top_of(s.target)
		if s.age >= s.flight:
			shots.remove_at(i)
			landed.emit(s)
			if not s.target.alive or s.target.side == s.side or s.target.distance_to(s.to) >= 0.8:
				continue
			if s.kind == "gas":
				_gas(s.target, s)
			else:
				if s.has("slow") and s.target is Unit and s.target.def.foot:
					s.target.slowed = s.slow
					s.target.slow_by = s.slow_by
				hurt(s.target, s.damage * _effect(s.kind, s.target), s.side)


## Everyone the front of a sound wave reaches is hit once, the shooter's own side less.
func _wave(s: Dictionary) -> void:
	var way: Vector2 = s.to - s.from
	var dir := way.normalized()
	var front: float = way.length() * minf(s.age / s.flight, 1.0)
	for u: Unit in units.duplicate():
		var off: Vector2 = u.pos - s.from
		var along := off.dot(dir)
		if u.alive and not u.carried and not s.hit.has(u) and along > maxf(0.0, front - 1.2) and along <= front and absf(off.cross(dir)) <= s.wide:
			s.hit[u] = true
			hurt(u, s.damage * _effect("sonic", u) * (s.share if u.side == s.side else 1.0), s.side)
	for b: Building in buildings.duplicate():
		if b.side != s.side and not s.hit.has(b) and b.distance_to(s.from + dir * front) < 0.1:
			s.hit[b] = true
			hurt(b, s.damage * _effect("sonic", b), s.side)


## The crew of a vehicle obeys the other side for a while. Its owner's own gas brings it back at once.
func _gas(u: Unit, s: Dictionary) -> void:
	if not can_hit({shot = "gas"}, u):
		return
	if s.side == u.owner:
		_come_back(u, s.rest)
		return
	u.gassed = s.seconds * u.trait_of("gas_share", 1.0)
	u.immune = 0.0
	u.set_meta("rest", s.rest)
	_change_side(u, s.side)
	notice.emit(u.owner, "Your %s was turned by gas" % u.def.name, "say:base_attacked")


func _come_back(u: Unit, rest: float) -> void:
	u.gassed = 0.0
	u.immune = rest
	_change_side(u, u.owner)


func _change_side(u: Unit, side: Side) -> void:
	u.side = side
	u.target = null
	u.order = Unit.Order.IDLE
	u.path.clear()
	u.goal = u.next
	turned.emit(u)


## A thumper only works in open sand, and only one of a side beats at a time.
func why_no_thump(u: Unit) -> String:
	if u.planted > 0.0:
		return "It is beating already"
	if worms.is_empty():
		return "There are no worms here"
	if u.moving() or not on_sand(u.cell) or concrete.has(u.cell):
		return "The thumper needs open sand"
	if units.any(func(o): return o.side == u.side and o.planted > 0.0):
		return "Another thumper is still beating"
	return ""


func plant(u: Unit) -> String:
	var why := why_no_thump(u)
	if why != "":
		return why
	u.path.clear()
	u.goal = u.cell
	u.order = Unit.Order.IDLE
	u.planted = u.def.traits.thump_seconds
	var near := worms.filter(func(w): return w.visible() and w.pos.distance_to(u.pos) < u.def.traits.hears_from)
	near.sort_custom(func(a, b): return a.pos.distance_to(u.pos) < b.pos.distance_to(u.pos))
	near.append_array(worms.filter(func(w): return not w.visible()))
	for w: Worm in near:
		if w.call_to(u):
			break
	return ""


func _beat(u: Unit, dt: float) -> void:
	var was := u.planted
	u.planted -= dt
	if int(was / 1.25) != int(u.planted / 1.25):
		thumped.emit(u)
	if u.planted <= 0.0:
		_take_away(u)


static func _effect(shot: String, what: RefCounted) -> float:
	return Catalog.effect(shot, "building" if what is Building else what.armor())


func hurt(what: RefCounted, amount: float, by: Side) -> void:
	what.hp -= amount
	if what is Unit:
		what.quiet = 0.0
	if what.side != by:
		under_attack.emit(what.side, what.middle())
	if what.hp > 0.0 or not what.alive:
		if what is Unit and not what is Aircraft and what.order == Unit.Order.IDLE and what.armed() and what.def.weapon != "charge" and what.target == null and what.guise.is_empty() and what.plan.is_empty() and what.leap.is_empty():
			var foe := _nearest_enemy(what.side, what.pos, 10.0, true, what.def)
			if foe:
				what.order = Unit.Order.HUNT
				what.hunt_goal = what.cell
				what.target = foe
		return
	var loser: Side = what.owner if what is Unit else what.side
	loser.stats.lost += 1
	if by != loser:
		by.stats.killed += 1
	if what is Unit:
		_take_away(what)
		if what.def.traits.has("blast_damage"):
			for o: Unit in units.duplicate():
				if o.alive and not o.carried and o.pos.distance_to(what.pos) < what.def.traits.blast_radius:
					hurt(o, what.def.traits.blast_damage, by)
	else:
		remove_building(what)
	_check_end()


func _check_end() -> void:
	if over:
		return
	for s in sides:
		if s.beaten or buildings.any(func(b): return b.side == s):
			continue
		s.beaten = true
		for a: Aircraft in air.filter(func(a): return a.side == s):
			a.load = null if a.load and a.load.owner == s else a.load
			_take_away(a)
		for u in units.filter(func(u): return u.owner == s):
			_take_away(u)
		for u in units.filter(func(u): return u.side == s):       # was only on loan
			_come_back(u, 0.0)
		var left := enemies_of(s)
		if s.human or left.size() == 1:
			over = true
			finished.emit(left[0])
			return
		defeated.emit(s)


# ---------------------------------------------------------------- clock

func step(dt: float) -> void:
	time += dt
	for s in sides:
		s.radar_off = maxf(0.0, s.radar_off - dt)
		_count_power(s)
		_produce(s, dt)
	heroes.step(dt)
	sight.step(dt)
	_looked -= dt
	if _looked <= 0.0:
		_looked = 0.2
		_look_around()
	for b: Building in buildings.duplicate():
		b.age += dt
		b.dark = maxf(0.0, b.dark - dt)
		b.stopped = maxf(0.0, b.stopped - dt)
		_guard(b, dt)
		if b.repairing:
			var fix := minf(b.max_hp() * 0.04 * dt, b.max_hp() - b.hp)
			var price: float = fix / b.max_hp() * maxf(b.def.cost, 400.0) * 0.4
			if fix <= 0.0:
				b.repairing = false
			elif b.side.credits >= price:
				b.side.credits -= price
				b.hp += fix
	for u: Unit in units.duplicate():
		if not u.alive:
			continue
		u.immune = maxf(0.0, u.immune - dt)
		u.slowed = maxf(0.0, u.slowed - dt)
		if u.def.traits.has("hero") and heroes.run(u, dt):
			continue
		if u.gassed > 0.0:
			u.gassed -= dt
			if u.gassed <= 0.0:
				_come_back(u, u.get_meta("rest", 8.0))
		if u.planted > 0.0:
			_beat(u, dt)
			continue
		if u.carried:
			if u.order == Unit.Order.HARVEST and u.job in ["seek", "return", "wait"]:
				_harvest(u, dt)
			continue
		if u.order == Unit.Order.HARVEST and not u.held:
			_harvest(u, dt)
		_fight(u, dt)
		_step(u, dt)
		_follow(u, dt)
	for a: Aircraft in air.duplicate():
		if a.alive:
			a.step(dt)
	_fly(dt)
	for w in worms:
		w.step(dt)
