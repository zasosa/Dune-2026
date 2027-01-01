class_name Sight
extends RefCounted
## Fog of war. Every side sees what is close to its units and buildings. Ground it has seen once stays uncovered,
## and it remembers the buildings there until it sees that they are gone. Switched off, everybody sees everything.

const OFTEN := 0.2                     ## seconds after which each side looks again
const PLAIN := 5.0                     ## how far a unit sees that has no sight of its own (harvester, carryall)
const FROM := {"yard": 9.0, "radar": 12.0, "rocket_post": 9.0, "airfield": 8.0}
const WALLS := 7.0                     ## and every other building

signal looked(side: Side)

var world: World
var on := false
var lit: Array[PackedByteArray] = []   ## for each side: what it sees now, one byte per tile
var known: Array[PackedByteArray] = [] ## and what it has ever seen
var ghosts: Array = []                 ## for each side: buildings that are gone without its knowledge
var spies := {}                        ## side -> [side whose eyes it shares, time until then]
var flares: Array = []                 ## spots that are lit for a while: [side, place in tiles, radius, time until then]
var air_seen := {}                     ## side -> armed enemy aircraft it has met
var _base: Array[PackedByteArray] = [] ## what the buildings of each side see
var _stale: Array[bool] = []
var _turn := 0
var _wait := 0.0
static var _spans := {}


func setup(w: World) -> void:
	world = w
	for s in w.sides:
		var none := PackedByteArray()
		none.resize(w.size * w.size)
		lit.append(none)
		known.append(none.duplicate())
		_base.append(none.duplicate())
		_stale.append(true)
		ghosts.append([])
	w.building_added.connect(func(b): _stale[b.side.index] = true)
	w.building_removed.connect(_gone)


## Looks around for everyone at once, before the battle begins.
func start() -> void:
	for s in world.sides:
		_look(s)


func step(dt: float) -> void:
	if not on:
		return
	_wait -= dt
	if _wait <= 0.0:
		_wait += OFTEN / world.sides.size()
		_turn = (_turn + 1) % world.sides.size()
		if not world.sides[_turn].beaten:
			_look(world.sides[_turn])


func sees(side: Side, c: Vector2i) -> bool:
	if not on:
		return true
	return c.x >= 0 and c.y >= 0 and c.x < world.size and c.y < world.size and lit[side.index][c.y * world.size + c.x] > 0


func sees_at(side: Side, p: Vector2) -> bool:
	return not on or sees(side, Vector2i(p.floor()))


func uncovered(side: Side, c: Vector2i) -> bool:
	if not on:
		return true
	return c.x >= 0 and c.y >= 0 and c.x < world.size and c.y < world.size and known[side.index][c.y * world.size + c.x] > 0


## Any tile of the building in sight right now?
func sees_building(side: Side, b: Building) -> bool:
	return not on or b.side == side or World.tiles_of(b.rect()).any(func(c): return sees(side, c))


func knows(side: Side, b: Building) -> bool:
	return not on or b.side == side or b.known_by.has(side)


## Enemy buildings as far as this side knows, with those it does not know to be gone.
func enemy_buildings(side: Side) -> Array:
	return world.buildings.filter(func(b): return b.side != side and knows(side, b)) + (ghosts[side.index] if on else [])


func flare(side: Side, at: Vector2, radius: float, seconds: float) -> void:
	if on:
		flares.append([side, at, radius, world.time + seconds])


func spy(side: Side, on_side: Side, seconds: float) -> void:
	spies[side] = [on_side, world.time + seconds]


func spying(side: Side) -> float:
	return maxf(0.0, spies[side][1] - world.time) if spies.has(side) else 0.0


func _gone(b: Building, _sold: bool) -> void:
	_stale[b.side.index] = true
	if on:
		for s in world.sides:
			if s != b.side and b.known_by.has(s) and not sees_building(s, b):
				ghosts[s.index].append(b)


## Half the width of a circle in each of its rows.
static func _circle(radius: float) -> PackedInt32Array:
	var key := roundi(radius * 2.0)
	if not _spans.has(key):
		var r := key / 2.0
		var list := PackedInt32Array()
		for dy in range(-int(r), int(r) + 1):
			list.append(int(sqrt(r * r - dy * dy) + 0.35))
		_spans[key] = list
	return _spans[key]


func _stamp(into: PackedByteArray, at: Vector2, radius: float) -> void:
	var n := world.size
	var spans := _circle(radius)
	@warning_ignore("integer_division")
	var half := spans.size() / 2
	var cx := int(at.x)
	var cy := int(at.y)
	for i in spans.size():
		var y := cy + i - half
		if y < 0 or y >= n:
			continue
		for k in range(y * n + maxi(cx - spans[i], 0), y * n + mini(cx + spans[i], n - 1) + 1):
			into[k] = 255


func _eyes(side: Side) -> PackedByteArray:
	var i := side.index
	if _stale[i]:
		_stale[i] = false
		var base := PackedByteArray()
		base.resize(world.size * world.size)
		for b in world.buildings:
			if b.side == side:
				_stamp(base, b.middle(), FROM.get(b.kind, WALLS))
		_base[i] = base
	var now := _base[i].duplicate()
	for u in world.units:
		if u.side == side and not u.carried:
			_stamp(now, u.pos, maxf(u.def.sight, PLAIN))
	for a in world.air:
		if a.side == side:
			_stamp(now, a.pos, maxf(a.def.sight, PLAIN) + 1.0)
	return now


func _look(side: Side) -> void:
	var i := side.index
	var now := _eyes(side)
	flares = flares.filter(func(f): return f[3] > world.time)
	for f in flares:
		if f[0] == side:
			_stamp(now, f[1], f[2])
	if spying(side) > 0.0:
		var theirs := _eyes(spies[side][0])
		for k in theirs.size():
			if theirs[k] > 0:
				now[k] = 255
	var old := known[i]
	var at := now.find(255)
	while at >= 0:                         # jumps from one lit stretch to the next
		old[at] = 255
		at = now.find(255, at + 1)
	known[i] = old
	lit[i] = now
	for b in world.buildings:
		if b.side != side and not b.known_by.has(side) and sees_building(side, b):
			b.known_by[side] = true
	ghosts[i] = ghosts[i].filter(func(b): return not sees_building(side, b))
	for a in world.air:
		if a.side != side and a.armed() and sees_at(side, a.pos):
			air_seen.get_or_add(side, {})[a] = true
	looked.emit(side)
