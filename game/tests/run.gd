extends SceneTree
## godot --headless --path game -s res://tests/run.gd [-- names]
## Checks the rules, above all that no two pictures ever cover each other.

const DT := 1.0 / 30.0
var failed := 0
var map: Dictionary


func _initialize() -> void:
	map = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/twin_plateaus.json"))
	var only := OS.get_cmdline_user_args()
	for name in ["names", "concrete", "unpaved", "crossing", "placement", "economy", "crowded", "production", "battle", "worms", "units", "levels", "air", "carryall", "heroes", "fog", "large"]:
		if only.is_empty() or name in only:
			var t := Time.get_ticks_msec()
			var problem: String = call("test_" + name)
			print("%s %s (%.1fs)%s" % ["ok  " if problem == "pass" else "FAIL", name, (Time.get_ticks_msec() - t) / 1000.0, "" if problem == "pass" else ": " + problem])
			failed += int(problem != "pass")
	quit(failed)


func world(seed_value := 1, credits := 2000.0, houses := ["i", "k"]) -> World:
	var w := World.new()
	w.setup(map, houses, credits, seed_value)
	return w


## Compares the boxes that hold the whole picture of every unit, and the outline of every building.
func overlap(w: World) -> String:
	return overlap_in(w)


static func overlap_in(w: World) -> String:
	for i in w.units.size():
		var a := w.units[i]
		if a.carried or not a.leap.is_empty():       # inside a building, or in the air
			continue
		var box: Rect2 = Art.unit_box(a.kind)
		var ra := Rect2(box.position + Iso.to_screen(a.shown), box.size)
		for j in range(i + 1, w.units.size()):
			var b := w.units[j]
			if b.carried or not b.leap.is_empty():
				continue
			var bb: Rect2 = Art.unit_box(b.kind)
			if ra.intersects(Rect2(bb.position + Iso.to_screen(b.shown), bb.size)):
				return "%s covers %s at %s" % [a.def.name, b.def.name, a.pos]
		for b in w.buildings:
			if ra.intersects(b.bounds):
				if World._hits(ra, b.strips) and _pixels_touch(a, b):
					return "%s covers %s at %s" % [a.def.name, b.def.name, a.pos]
	for i in w.buildings.size():
		for j in range(i + 1, w.buildings.size()):
			if World._strips_touch(w.buildings[i].strips, w.buildings[j].strips):
				return "%s covers %s" % [w.buildings[i].def.name, w.buildings[j].def.name]
	return ""


## What each hero promises on the page the owner approved.
func test_heroes() -> String:
	var here := Vector2i(28, 38)
	# one at a time, and ninety seconds before the next
	var w := world(1, 9000.0, ["t", "k"])
	var side := w.sides[0]
	for kind: String in ["power", "refinery", "power", "barracks"]:
		var brain := Opponent.new()
		brain.setup(w, side, "normal")
		w.add_building(kind, side, brain._find_place(kind))
	if w.start(side, "muaddib"):
		return "a hero without yard level 3"
	side.level = 3
	side.speed = 1.0
	var came := []
	w.hero_came.connect(func(u): came.append(u))
	if not w.start(side, "muaddib") or w.start(side, "muaddib"):
		return "the order for a hero"
	run(w, 32.0)
	if came.size() != 1 or w.start(side, "muaddib") or w.heroes.why_not_train(side, "muaddib") != "In the battle":
		return "a second hero, %d came, line %s, power %d/%d, door %s" % [came.size(), side.lines.barracks, side.used, side.made, w.buildings.map(func(b): return [b.kind, b.door])]
	w.hurt(came[0], 9999.0, w.sides[1])
	run(w, 88.0)
	if w.start(side, "muaddib"):
		return "a new hero after 88 s"
	run(w, 3.0)
	if not w.start(side, "muaddib"):
		return "no new hero after 91 s"
	# Muad'Dib: warning, then everyone hostile in the circle is gone; worms leave him and his soldiers alone
	w = bare(["t", "k"])
	var m := put(w, "muaddib", 0, here)
	var sand := m.cell
	for r in range(5, 12):
		for c in World.ring(m.cell, r):
			if w.open_sand(c) and w.navs["tank"].open(c) and sand == m.cell:
				sand = c
	var tank := put(w, "tank", 1, sand)
	var own := put(w, "rifleman", 0, sand + Vector2i(1, 1))
	var far := put(w, "tank", 1, tank.cell + Vector2i(4, 0))
	for u in [tank, far, own, m]: u.reload = 999.0
	if w.heroes.use(m, tank.cell) != "" or w.heroes.calls.size() != 1:
		return "no worm came: %s" % w.heroes.why_not(m, tank.cell)
	if w.heroes.use(m, tank.cell) == "":
		return "two worms at once"
	var spot := w.heroes.calls[0].pos
	run(w, 3.9)
	if not tank.alive:
		return "the worm struck without the full warning"
	own.pos = spot + Vector2(0.5, 0.5)
	own.cell = Vector2i(own.pos.floor())
	run(w, 2.0)
	if tank.alive or not tank.swallowed or not own.alive or not far.alive or not w.heroes.calls.is_empty() and w.heroes.calls[0].state == Worm.State.CALLED:
		return "called worm: tank %s, own soldier %s, tank further off %s" % [tank.alive, own.alive, far.alive]
	var rock: Vector2i = w.buildings[0].cell
	m.wait = 0.0
	if w.heroes.use(m, rock) == "":
		return "a worm in the rock"
	var ear := Worm.new()
	ear.setup(w, 9.0)
	own = put(w, "rifleman", 0, m.cell + Vector2i(1, 1))
	var lone := put(w, "rifleman", 0, far.cell + Vector2i(6, 0))
	if ear.hears(m) > 0.0 or ear.hears(own) > 0.0 or (w.on_sand(lone.cell) and lone.pos.distance_to(m.pos) > 4.0 and ear.hears(lone) <= 0.0):
		return "whom the worm hears around Muad'Dib"
	# he walks there first when the spot is too far away
	m.wait = 0.0
	var away := sand
	for r in range(14, 18):
		for c in World.ring(m.cell, r):
			if w.open_sand(c) and away == sand: away = c
	w.heroes.use(m, away)
	if w.heroes.calls.any(func(c): return c.state == Worm.State.CALLED):
		return "a worm from %.0f tiles" % Vector2(away - m.cell).length()
	run(w, 9.0)
	if m.wait <= 0.0:
		return "he never got close enough: %s, plan %s" % [m.cell, m.plan]
	# Feyd: kills a soldier at once, wounds a vehicle, lands on free ground, and his darts slow soldiers
	w = bare(["k", "i"])
	var f := put(w, "feyd", 0, here)
	var man := put(w, "rocketeer", 1, here + Vector2i(4, 0))
	for u in [f, man]: u.reload = 999.0
	f.hp = 100.0
	if w.heroes.use(f, man) != "":
		return "no leap"
	for i in int(1.0 / DT):
		w.step(DT)
		var o := overlap(w)
		if o != "":
			return o
	if man.alive or absf(f.hp - 180.0) > 1.0 or f.wait > 12.0 or f.wait < 10.0:
		return "leap on a soldier: alive %s, health %.0f, wait %.1f" % [man.alive, f.hp, f.wait]
	var big := put(w, "tank", 1, f.cell + Vector2i(3, 0))
	big.hp = 400.0
	big.reload = 999.0
	f.wait = 0.0
	w.heroes.use(f, big)
	run(w, 1.0)
	if not big.alive or absf(big.hp - 50.0) > 6.0 or f.wait < 23.0:
		return "leap on a tank: %.0f left, wait %.1f" % [big.hp, f.wait]
	var runner := put(w, "rifleman", 1, f.cell + Vector2i(0, 3))
	runner.hp = 999.0
	big.hp = 0.0
	w._take_away(big)
	f.reload = 0.0
	run(w, 1.5)
	if runner.slowed <= 0.0:
		return "the dart does not slow"
	# Duncan: shots from outside stop, his own go out, whoever walks in fights on; the sword kills a soldier at once
	w = bare(["i", "k"])
	var d := put(w, "duncan", 0, here)
	var guard := put(w, "tank", 0, here + Vector2i(1, 1))
	var foe := put(w, "tank", 1, here + Vector2i(5, 0))
	foe.hp = 9999.0
	d.reload = 999.0
	w.order_attack([foe] as Array[Unit], guard)
	w.order_attack([guard] as Array[Unit], foe)
	w.heroes.use(d)
	run(w, 7.0)
	if guard.hp < guard.max_hp() or foe.hp >= 9999.0:
		return "shield: own tank %.0f, enemy lost %.0f" % [guard.hp, 9999.0 - foe.hp]
	run(w, 4.0)
	if guard.hp >= guard.max_hp():
		return "the shield never ends"
	w = bare(["i", "k"])
	d = put(w, "duncan", 0, here)
	man = put(w, "rifleman", 1, here + Vector2i(3, 0))
	man.reload = 999.0
	run(w, 5.0)
	if man.alive:
		return "Duncan leaves a soldier alone who stands %.1f away" % man.pos.distance_to(d.pos)
	big = put(w, "tank", 1, d.cell + Vector2i(4, 0))
	big.reload = 999.0
	w.order_attack([d] as Array[Unit], big)
	run(w, 20.0)
	if big.alive:
		return "Duncan cannot reach a tank, it has %.0f left, %.1f away" % [big.hp, big.pos.distance_to(d.pos)]
	var hall := w.add_building("power", w.sides[1], w.buildings[1].cell + Vector2i(-5, 0)) if w.why_not("power", w.sides[1], w.buildings[1].cell + Vector2i(-5, 0)) == "" else w.buildings[1]
	var full := hall.hp
	w.order_attack([d] as Array[Unit], hall)
	run(w, 40.0)
	if hall.hp >= full:
		return "Duncan cannot hit a building, he is %.1f away" % hall.distance_to(d.pos)
	# the Face Dancer: ignored in disguise, found out by posts and heroes, and what happens in each building
	w = bare(["v", "k"])
	var x := put(w, "dancer", 0, here)
	man = put(w, "rifleman", 1, here + Vector2i(3, 0))
	guard = put(w, "tank", 1, here + Vector2i(5, 1))
	for u in [x, man, guard]: u.reload = 1.0
	if w.heroes.use(x, man) != "" or x.guise.is_empty():
		return "no disguise"
	run(w, 4.0)
	if x.hp < x.max_hp() or x.guise.is_empty() or man.hp < man.max_hp():
		return "the disguise does not hold: health %.0f" % x.hp
	w.order_attack([x] as Array[Unit], man)
	run(w, 2.0)
	if not x.guise.is_empty() or x.hp >= x.max_hp():
		return "a shot does not end the disguise"
	w = bare(["v", "k"])
	x = put(w, "dancer", 0, here)
	var theirs := put(w, "feyd", 1, here + Vector2i(9, 0))
	theirs.reload = 999.0
	x.guise = {side = w.sides[1], kind = "rifleman"}
	run(w, 0.5)
	if x.guise.is_empty():
		return "found out from afar"
	w.order_move([x] as Array[Unit], theirs.cell + Vector2i(-3, 0))
	run(w, 5.0)
	if not x.guise.is_empty():
		return "a hero does not see through the disguise"
	w = bare(["v", "k"])
	var foes: Side = w.sides[1]
	foes.credits = 4000.0
	for kind: String in ["power", "refinery", "barracks", "works", "radar"]:
		var ai := Opponent.new()
		ai.setup(w, foes, "normal")
		var at := ai._find_place(kind)
		if at.x < 0:
			return "no place for " + kind
		var b := w.add_building(kind, foes, at)
		w.units.assign(w.units.filter(func(u): return u.kind != "harvester"))
		x = put(w, "dancer", 0, here)
		w._count_power(foes)
		var made := foes.made
		if w.heroes.order_enter(x, b) != "":
			return "cannot enter a " + b.def.name
		var t := 0.0
		while x.hideout == null and t < 40.0:
			w.step(DT)
			t += DT
		if x.hideout == null:
			return "never got into the %s, %.1f away" % [b.def.name, b.distance_to(x.pos)]
		w.step(DT)
		var worked: bool = {"power": foes.made < made, "refinery": foes.credits == 3500.0 and w.sides[0].credits == 500.0, "barracks": b.stopped > 29.0, "works": b.stopped > 29.0, "radar": foes.radar_off > 29.0}[kind]
		if not worked:
			return "nothing happened in the " + b.def.name
		run(w, 5.5)
		if x.hideout or x.carried or not x.guise.is_empty() or w.heroes.why_not_enter(x, b) == "":
			return "after the %s" % b.def.name
		var o := overlap(w)
		if o != "":
			return o
		w._take_away(x)
	# out of a fight they heal
	x = put(w, "dancer", 0, Vector2i(12, 30))
	x.hp = 100.0
	x.quiet = 0.0
	run(w, 9.5)
	if x.hp > 100.0:
		return "heals too early"
	run(w, 10.6)
	return "pass" if absf(x.hp - 130.0) < 3.0 else "healed to %.0f" % x.hp


static var _images := {}


static func _image(path: String) -> Image:
	if not _images.has(path):
		_images[path] = (load(path) as Texture2D).get_image()
	return _images[path]


## Compares the pictures themselves, two pixels at a time.
static func _pixels_touch(u: Unit, b: Building) -> bool:
	var art := Art.unit(u.owner.house, u.kind)
	var ba := Art.building(b.side.house, b.kind)
	var wall := _image("res://art/buildings/%s.png" % Art.key(b.side.house, b.kind))
	var corner := Iso.to_screen(Vector2(b.cell)) + Vector2(ba.origin[0], ba.origin[1])
	for part in ["body", "turret"]:
		if not art.sheets.has(part):
			continue
		var s: Dictionary = art.sheets[part]
		var im := _image("res://art/units/%s_%s.png" % [Art.unit_key(u.owner.house, u.kind), part])
		var f := UnitView.frame_of(u.aim if part == "turret" else u.facing, 32)
		if u.def.foot:
			f = 8 + posmod(-UnitView.frame_of(u.facing, 8), 8) * 6
		var from := Vector2i(f % int(s.cols), f / int(s.cols)) * Vector2i(int(s.size[0]), int(s.size[1]))
		for y in range(0, int(s.size[1]), 2):
			for x in range(0, int(s.size[0]), 2):
				if im.get_pixel(from.x + x, from.y + y).a < 0.5:
					continue
				var at: Vector2 = Iso.to_screen(u.shown) + (Vector2(s.offset[0], s.offset[1]) + Vector2(x, y)) * art.scale
				var w: Vector2i = Vector2i(((at - corner) / ba.scale).floor())
				if w.x >= 0 and w.y >= 0 and w.x < wall.get_width() and w.y < wall.get_height() and wall.get_pixelv(w).a > 0.5:
					# the bare slab is ground; only what stands on it counts
					if World._hits(Rect2(at, Vector2.ONE), b.strips):
						return true
	return false


func test_names() -> String:
	for kind: String in Catalog.BUILD_MENU + Catalog.SLAB_MENU:
		var d := Catalog.info(kind)
		if d.name.strip_edges() == "" or d.name.contains("_") or d.text == "" or d.cost <= 0:
			return kind
		for h in Catalog.HOUSES:
			if (Catalog.paves(h) or not Catalog.SLABS.has(kind)) and not ResourceLoader.exists("res://art/icons/%s_%s.png" % [h, kind]):
				return "no picture for " + kind
	for h: String in Catalog.HOUSES:
		var seen := {}
		for kind: String in Catalog.BUILDINGS.keys() + Catalog.units(h).keys() + Catalog.SLABS.keys():
			var d := Catalog.info(kind, h)
			if d.name.strip_edges() == "" or d.name.contains("_") or d.text == "" or (d.cost <= 0 and kind != "yard"):
				return kind
			if seen.has(d.name):
				return "two things are called " + d.name
			seen[d.name] = true
			if not Catalog.by_yard(kind) and not ResourceLoader.exists("res://art/icons/%s_%s.png" % [h, kind]):
				return "no picture for " + kind
	return "pass"


## The worm takes what lingers on open sand, leaves rock alone, and gives fair warning.
func test_worms() -> String:
	var w := World.new()
	w.worms_on = true
	w.setup(map, ["i", "k"], 0.0, 3)
	if w.worms.size() != 1:
		return "%d worms on a small map" % w.worms.size()
	var worm := w.worms[0]
	for c in w.worm_sand:
		for q in World.ring(c, 1):
			if w.terrain[q.y][q.x] != "s":
				return "worm sand next to rock at %s" % c
	var side := w.sides[0]
	var warned := []
	w.wormsign.connect(func(_worm, u): warned.append([u, w.time]))
	# a harvester at work, a soldier who stands still nearby, and a tank on rock
	var spot := w.worm_sand[0]
	for c in w.worm_sand:
		if Vector2(c).distance_to(Vector2(28, 38)) < Vector2(spot).distance_to(Vector2(28, 38)):
			spot = c
	var prey := w.add_unit("tank", side, spot)
	worm.state = Worm.State.ROAM
	worm.clock = 99.0
	for c in w.worm_sand:
		if absf(Vector2(c).distance_to(Vector2(spot)) - 6.0) < 0.6:
			worm.pos = Iso.center(c)
	var rock := w.units.filter(func(u): return u != prey)
	for i in int(25 / DT):
		w.step(DT)
		if not w.on_sand(Vector2i(worm.pos.floor())):
			return "the worm left the sand at %s" % worm.pos
	if prey.alive or not prey.swallowed or worm.eaten != 1:
		return "the tank on the sand is still there"
	if warned.is_empty() or warned[0][0] != prey:
		return "no warning"
	if not rock.all(func(u): return u.alive):
		return "someone was eaten on rock"
	# one that runs for the rock in time gets away
	var runner := w.add_unit("harvester", side, spot)
	runner.job = "go"
	worm.state = Worm.State.ROAM
	worm.clock = 99.0
	worm.pos = Vector2(spot) + Vector2(0.5, 0.5)
	for c in w.worm_sand:
		if absf(Vector2(c).distance_to(Vector2(spot)) - 11.0) < 0.6:
			worm.pos = Iso.center(c)
	w.to_rock(runner)
	for i in int(20 / DT):
		w.step(DT)
	if not runner.alive:
		return "a harvester that fled at once was caught"
	# a whole battle with worms: they feed, and nobody is crippled
	w = World.new()
	w.worms_on = true
	w.setup(Game.load_map("six_citadels"), ["t", "k", "i", "v"], 2000.0, 5)
	var players := w.sides.map(func(s): var o := Opponent.new(); o.setup(w, s, "normal"); o.next_wave = 9999.0; return o)
	var by_kind := {}
	w.unit_removed.connect(func(u): if u.swallowed: by_kind[u.kind] = by_kind.get(u.kind, 0) + 1)
	for i in int(330 / DT):
		w.step(DT)
		for o in players: o.step(DT)
		if i % 30 == 0:
			var o := overlap(w)
			if o != "":
				return o
	print("     five and a half minutes with two worms: eaten %s, income %s" % [by_kind, w.sides.map(func(s): return int(s.stats.mined))])
	return "pass" if w.sides.all(func(s): return s.stats.mined > 1400) else "a house starved"


## Two mixed groups drive through each other in the open desert; all must arrive, none may touch.
func test_crossing() -> String:
	for seed_value in (int(OS.get_environment("SEEDS")) if OS.has_environment("SEEDS") else 3):
		var w := world(seed_value + 1)
		w.units.clear()
		var groups: Array = [[], []]
		var kinds := ["tank", "tank", "buggy", "rifleman", "launcher", "rocketeer", "tank", "rifleman", "harvester", "buggy", "tank", "rifleman"]
		var spots := [Vector2i(20, 33), Vector2i(35, 20)]
		for g in 2:
			for k in kinds:
				var u := w.add_unit(k, w.sides[0], w.free_cell(k, spots[g]))
				u.order = Unit.Order.IDLE
				groups[g].append(u)
		for g in [0, 1, 0]:    # the first group chooses again once the others are under way
			var list: Array[Unit] = []
			list.assign(groups[g])
			w.order_move(list, spots[1 - g])
		var t := 0.0
		while t < 150.0:
			w.step(DT)
			t += DT
			var o := overlap(w)
			if o != "":
				return o
			if w.units.all(func(u): return u.parked()):
				break
		var far := 0
		for g in 2:
			for u: Unit in groups[g]:
				if u.pos.distance_to(Vector2(spots[1 - g])) > 13.0:      # a big vehicle may only find room at the edge of the crowd
					far += 1                 # rarely one that had arrived is pushed far aside by the others
					if far < 2:
						continue
					print("     goal %s cell %s path %d tries %d order %d open %s hit %s" % [u.goal, u.cell, u.path.size(), u.tries, u.order, w.navs[u.kind].open(u.goal), w.claims_hit(w.navs[u.kind].box_at(u.goal), u).map(func(o): return [o.kind, o.cell, o.parked()])])
					return "%s stopped %.0f tiles short after %.0fs (seed %d)" % [u.def.name, u.pos.distance_to(Vector2(spots[1 - g])), t, seed_value]
		print("     all 24 through in %.0f s, %d still shuffling" % [t, w.units.filter(func(u): return not u.parked()).size()])
	return "pass"


func test_placement() -> String:
	var w := world()
	w.units.clear()
	var side := w.sides[0]
	var placed := 0
	for round_no in 4:
		for kind in ["power", "refinery", "barracks", "works", "radar", "rocket_post"]:
			var ai := Opponent.new()
			ai.setup(w, side, "normal")
			ai.stuck_on = round_no * 2
			var at := ai._find_place(kind)
			if at.x >= 0:
				w.add_building(kind, side, at)
				placed += 1
	var o := overlap(w)
	if o != "":
		return o
	print("     %d buildings fit on one plateau" % placed)
	if placed < 10:
		return "only %d buildings fit" % placed
	if w.why_not("power", side, Vector2i(29, 44)) != "Build on solid rock":
		return "built on sand"
	if not w.why_not("power", side, w.buildings[0].cell + Vector2i(3, 0)).begins_with("Too close"):
		return "built wall to wall"
	return "pass"


## The concrete rules: starting health by coverage, exit rows, edges, the desert house and what stays behind.
func test_concrete() -> String:
	var w := world(1, 2000.0, ["t", "k"])                # the Fremen do not pave, Harkonnen does
	var t := w.sides[0]
	var k := w.sides[1]
	var yard: Building = w.buildings[1]
	if yard.hp != 3000 or w.concrete.size() != 9:
		return "the first yard is not on concrete"
	if w.start(t, "slab2"):
		return "the Fremen can order concrete"
	if w.start(k, "slab3"):
		return "3x3 without the upgrade"
	w.units.clear()
	var at := yard.cell + Vector2i(-2, 0)
	if w.why_not("slab2", k, at) != "" or w.why_not("slab2", k, at + Vector2i(-1, 0)) == "" or w.why_not("slab2", k, yard.cell) == "":
		return "concrete edge rule"
	if w.why_not("slab2", k, at + Vector2i(0, -2)) == "":
		return "concrete touches only at a corner"
	for n in 5:                                         # a power plant on 0 to 4 paved tiles
		var c := Vector2i(20, 20)
		w.concrete.clear()
		for i in n:
			w.concrete[c + Vector2i(i % 2, int(i / 2.0))] = k
		var b := w.add_building("power", k, c)
		if b.hp != roundf(800 * (0.8 + 0.05 * n)) or k.made != roundi(100 * b.hp / 800.0):
			return "plant on %d tiles has %d health and makes %d" % [n, b.hp, k.made]
		w.remove_building(b)
		if w.concrete.size() != n:
			return "concrete went with the building"
	w.concrete.clear()
	w._pave(k, Rect2i(20, 20, 3, 2))
	if w.coverage("works", k, Vector2i(20, 20)) != 1.0 or w.coverage("yard", k, Vector2i(20, 20)) >= 1.0:
		return "the exit row"
	if w.coverage("works", t, Vector2i(20, 20)) != 1.0 or w.buildings[0].hp != 3200:
		return "the Fremen start damaged"
	return "pass"


## Every house can put up every building without laying a single slab, wherever a player squeezes them in.
## Houses with concrete start them at 80% health, the Fremen at full health.
func test_unpaved() -> String:
	for house: String in Catalog.HOUSES:
		for order: Array in [Catalog.BUILD_MENU, ["power", "refinery", "radar", "rocket_post", "works", "barracks"], ["power", "barracks", "refinery", "power", "works", "radar", "rocket_post"]]:
			for seed_value in 4:
				var w := world(seed_value, 9000.0, [house, "t" if house == "i" else "i"])
				var side := w.sides[0]
				var home: Vector2i = w.buildings[0].cell
				for kind: String in order:
					var spots := []
					for r in range(1, 13):
						for c in World.ring(home, r):
							if spots.size() < 3 and w.why_not(kind, side, c) == "" and w.coverage(kind, side, c) in ([1.0] if house == "t" else [0.0]):
								spots.append(c)
					if spots.is_empty():
						return "%s: no place for %s without concrete, after %s" % [Catalog.HOUSES[house].name, Catalog.title(kind), w.buildings.filter(func(b): return b.side == side).map(func(b): return b.kind)]
					var b := w.add_building(kind, side, spots[seed_value % spots.size()])
					var share := b.hp / b.max_hp()
					if absf(share - (1.0 if house == "t" else 0.8)) > 0.002:
						return "%s: %s starts with %d%%" % [Catalog.HOUSES[house].name, b.def.name, roundi(share * 100)]
	return "pass"


func test_economy() -> String:
	var w := world(1, 0.0)
	var side := w.sides[0]
	w.time = 0.1
	var ai := Opponent.new()
	ai.setup(w, side, "normal")
	for kind in ["power", "refinery"]:
		var at := ai._find_place(kind)
		if at.x < 0:
			return "no place for %s" % kind
		w.add_building(kind, side, at)
	side.income = 1.0
	var t := 0.0
	while t < 240.0:
		w.step(DT)
		t += DT
		if OS.has_environment("TRACE") and int(t * 30) % 150 == 0:
			for u in w.units:
				if u.kind == "harvester":
					print("%.0f %s %s goal %s cargo %.0f tries %d" % [t, u.job, u.cell, u.goal, u.cargo, u.tries])
		if int(t * 30) % 6 == 0:
			var o := overlap(w)
			if o != "":
				return o
	print("     one harvester brought %d credits in 4 minutes" % side.stats.mined)
	return "pass" if side.stats.mined >= 1400 else "only %d credits" % side.stats.mined


## The same with a dozen tanks and soldiers parked all over the base.
func test_crowded() -> String:
	for house in Catalog.HOUSES:
		for seed_value in 3:
			var r := crowded(house, seed_value + 1)
			if r != "pass":
				return "%s %d: %s" % [house, seed_value + 1, r]
	return "pass"


func crowded(house: String, seed_value: int) -> String:
	var w := World.new()
	w.setup(map, [house, "k"], 0.0, seed_value)
	var side := w.sides[0]
	w.time = 0.1
	var ai := Opponent.new()
	ai.setup(w, side, "normal")
	side.income = 1.0
	for kind in ["power", "refinery", "barracks", "works", "power"]:
		ai.stuck_on = 0
		var at := ai._find_place(kind)
		while at.x < 0 and ai.stuck_on < 20:
			ai.stuck_on += 1
			at = ai._find_place(kind)
		if at.x < 0:
			return "no place for %s" % kind
		w.add_building(kind, side, at)
	for i in 8 + seed_value * 2:
		var near := side_building(w, side, ["refinery", "works", "yard"][i % 3])
		var kind: String = [Catalog.main_vehicle(house), "rifleman", "buggy"][i % 3]
		var at := w.free_cell(kind, near.door + Vector2i(i % 4 - 1, i % 3), null, [], 14, true)
		w.add_unit(kind, side, at)
	w.add_unit("harvester", side, w.free_cell("harvester", Vector2i(28, 38)))
	var t := 0.0
	while t < 240.0:
		w.step(DT)
		t += DT
		if int(t * 30) % 6 == 0:
			var o := overlap(w)
			if o != "":
				return o
	print("     %s %d: two harvesters brought %d credits in 4 minutes" % [house, seed_value, side.stats.mined])
	return "pass" if side.stats.mined >= 2100 else "only %d credits" % side.stats.mined


func side_building(w: World, side: Side, kind: String) -> Building:
	for b in w.buildings:
		if b.side == side and b.kind == kind:
			return b
	return null


func test_production() -> String:
	var w := world(1, 9000.0)
	var side := w.sides[0]
	for kind in ["refinery", "power"]:
		if w.start(side, kind) != (kind == "power"):
			return "%s ignores what it needs" % kind
	var ai := Opponent.new()
	ai.setup(w, side, "normal")
	side.speed = 1.0
	for i in int(200 / DT):
		w.step(DT)
		ai.step(DT)
		if i % 6 == 0:
			var o := overlap(w)
			if o != "":
				return o
	var kinds := {}
	for u in w.units:
		if u.side == side:
			kinds[u.kind] = kinds.get(u.kind, 0) + 1
	print("     after 200 s: ", kinds)
	return "pass" if ["tank", "buggy", "launcher", "sonic_tank"].map(func(k): return kinds.get(k, 0)).reduce(func(a, b): return a + b) > 3 else "no vehicles"


## The rules of the special units.
func test_units() -> String:
	var here := Vector2i(28, 38)
	# sound goes through everyone in a line, own units take half
	var w := bare(["i", "k"])
	var s := put(w, "sonic_tank", 0, here)
	var foes := [put(w, "tank", 1, here + Vector2i(3, 0)), put(w, "tank", 1, here + Vector2i(5, 0))]
	var friend := put(w, "tank", 0, here + Vector2i(9, 0))
	var beside := put(w, "tank", 1, here + Vector2i(4, 4))
	for u in [friend, beside] + foes: u.reload = 99.0
	w.order_attack([s] as Array[Unit], foes[0])
	run(w, 2.4)
	var dealt: float = 72 * 0.8
	if foes.any(func(u): return absf(u.max_hp() - u.hp - dealt) > 0.1) or friend.hp < friend.max_hp() or beside.hp < beside.max_hp():
		return "sonic wave: %s %s %s" % [foes.map(func(u): return u.max_hp() - u.hp), friend.hp, beside.hp]
	foes[1].hp = 0.0
	w._take_away(foes[1])
	friend.pos = foes[1].pos
	friend.cell = foes[1].cell
	friend.next = friend.cell
	friend.goal = friend.cell
	var before := friend.hp
	run(w, 2.6)
	if absf(before - friend.hp - dealt / 2.0) > 0.1:
		return "own tank in the wave lost %.1f" % (before - friend.hp)
	# gas: twelve seconds of service, then back home and safe for a while; no soldiers, no harvesters
	w = bare(["v", "k"])
	var d := put(w, "deviator", 0, here)
	var tank := put(w, "tank", 1, here + Vector2i(4, 0))
	var man := put(w, "rifleman", 1, here + Vector2i(3, 3))
	var reaper := put(w, "harvester", 1, here + Vector2i(0, 5))
	reaper.order = Unit.Order.IDLE
	for u in [tank, man]: u.reload = 99.0
	d.hp = 200.0
	run(w, 3.0)
	if tank.side != w.sides[0] or tank.owner != w.sides[1] or man.side != w.sides[1] or reaper.side != w.sides[1]:
		return "gas turned the wrong ones"
	var t := 0.0
	while tank.side == w.sides[0] and t < 20.0:
		w.step(DT)
		t += DT
	if t < 8.0 or t > 12.1 or tank.immune < 7.5:
		return "gas wore off after %.1f s" % t
	run(w, 4.0)
	if tank.side != w.sides[1]:
		return "gas worked again at once"
	# a house that is beaten takes its lent out vehicles with it and gives back what it had taken
	w._gas(tank, {side = w.sides[0], seconds = 12.0, rest = 8.0}) if tank.immune <= 0.0 else null
	tank.immune = 0.0
	w._gas(tank, {side = w.sides[0], seconds = 12.0, rest = 8.0})
	for b in w.buildings.duplicate():
		if b.side == w.sides[1]: w.remove_building(b)
	w._check_end()
	if tank.alive or not w.over:
		return "a turned tank outlived its house"
	# the Devastator takes its neighbours with it
	w = bare(["k", "i"])
	var big := put(w, "devastator", 0, here)
	var near := put(w, "rifleman", 0, here + Vector2i(1, 0))
	var away := put(w, "tank", 1, here + Vector2i(5, 0))
	away.reload = 99.0
	big.reload = 99.0
	w.hurt(big, 5000.0, w.sides[1])
	if near.alive or away.hp < away.max_hp():
		return "the blast of the Devastator"
	# Fedaykin: unseen beyond four tiles until they fire
	w = bare(["t", "k"])
	var f := put(w, "fedaykin", 0, here)
	var guard := put(w, "tank", 1, here + Vector2i(4, 2))
	f.reload = 99.0
	run(w, 1.5)
	if guard.target or w.seen(f, w.sides[1]):
		return "a hidden Fedaykin was seen"
	f.reload = 0.0
	run(w, 1.0)
	if guard.target != f or not w.seen(f, w.sides[1]):
		return "a Fedaykin who fired stays unseen"
	# Saboteur: walks up to a building and takes 1000 off it
	w = bare(["v", "k"])
	var yard: Building = w.buildings[1]
	var m := put(w, "saboteur", 0, yard.cell + Vector2i(1, 9))
	w.order_attack([m] as Array[Unit], yard)
	run(w, 14.0)
	if m.alive or yard.hp != yard.max_hp() - 1000.0:
		return "the saboteur at %s, %s, yard %s at %d" % [m.cell, m.alive, yard.cell, yard.hp]
	for kind: String in ["power", "refinery", "barracks", "works", "radar", "rocket_post"]:
		var at := Vector2i(-1, -1)
		var ai := Opponent.new()
		ai.setup(w, w.sides[1], "normal")
		at = ai._find_place(kind)
		if at.x < 0:
			continue
		var b := w.add_building(kind, w.sides[1], at)
		b.age = -99.0
		m = put(w, "saboteur", 0, here)
		w.order_attack([m] as Array[Unit], b)
		run(w, 45.0)
		if m.alive:
			return "the saboteur cannot reach the %s at %s, stands at %s, %.1f away" % [kind, b.cell, m.cell, b.distance_to(m.pos)]
	# Thumper: calls a worm that is still far away, and spares nobody near it
	w = World.new()
	w.worms_on = true
	w.setup(map, ["t", "k"], 0.0, 3)
	w.units.clear()
	var spot := w.worm_sand[0]
	for c in w.worm_sand:
		if Vector2(c).distance_to(here) < Vector2(spot).distance_to(here): spot = c
	var th := put(w, "thumper", 0, spot)
	if not "thumper" in w.unit_menu(w.sides[0]) or "thumper" in bare(["t", "k"]).unit_menu(w.sides[0]):
		return "thumper in the menu"
	if w.plant(th) != "" or w.worms[0].state != Worm.State.HUNT:
		return "no worm follows the thumper"
	run(w, 26.0)
	if th.alive or not th.swallowed:
		return "the worm did not take the thumper"
	return "pass"


## The yard's levels open what they should, for every house, and nothing else is built meanwhile.
func test_levels() -> String:
	for house: String in Catalog.HOUSES:
		var w := world(1, 20000.0, [house, "k" if house != "k" else "i"])
		var side := w.sides[0]
		var special: String = {"i": "sonic_tank", "k": "devastator", "v": "deviator", "t": "thumper"}[house]
		var siege: String = {"i": "launcher", "k": "launcher", "v": "saboteur", "t": "sand_crawler"}[house]
		if w.start(side, "level2"):
			return house + ": level 2 without a radar"
		for kind: String in ["power", "refinery", "power", "barracks", "radar"]:
			var brain := Opponent.new()
			brain.setup(w, side, "normal")
			w.add_building(kind, side, brain._find_place(kind))
		if w.start(side, "airfield") or not w.missing(side, siege).has("level2") or w.start(side, "level3"):
			return house + ": something is open too early"
		side.speed = 1.0
		if not w.start(side, "level2") or w.start(side, "power"):
			return house + ": the upgrade does not keep the yard busy"
		var money := side.credits
		for i in int(21.0 / DT):
			w._count_power(side)
			w._produce(side, DT)
		if side.level != 2 or absf(money - side.credits - 500.0) > 1.0 or not side.lines.yard.is_empty():
			return "%s: level %d after 21 s, paid %d" % [house, side.level, money - side.credits]
		if w.missing(side, siege).has("level2") or not w.missing(side, special).has("level3") or not w.missing(side, "level3").has("works"):
			return house + ": level 2 opens the wrong things"
		if w.start(side, "level2"):
			return house + ": level 2 twice"
		side.level = 3
		if w.missing(side, special).any(func(n): return n.begins_with("level")):
			return house + ": the special unit stays closed"
	return "pass"


func field(w: World, side: int, at: Vector2i) -> Building:
	for i in 3:
		w.sides[side].level = 2
	return w.add_building("airfield", w.sides[side], at)


func fly(w: World, kind: String, side: int, b: Building) -> Aircraft:
	return w.add_aircraft(kind, w.sides[side], b.middle(), b, b.pads.find(null))


## Attack, flight home, reloading, a full airfield, and everything that shoots back.
func test_air() -> String:
	var w := bare(["i", "k"])
	var b := field(w, 0, Vector2i(10, 24))
	w.add_building("power", w.sides[0], Vector2i(5, 24))
	var a := fly(w, "ornithopter", 0, b)
	var tank := put(w, "tank", 1, Vector2i(34, 26))
	w.order_attack([a] as Array[Unit], tank)
	var top := 0.0
	var home_again := 0.0
	for i in int(40.0 / DT):
		w.step(DT)
		top = maxf(top, a.alt)
		if a.ammo == 0 and a.state == Aircraft.State.PAD and home_again == 0.0:
			home_again = w.time
	if absf(tank.max_hp() - tank.hp - 4 * 45 * 1.25) > 1.0 or tank.def.hp != tank.max_hp():
		return "four rockets did %.0f damage to a tank" % (tank.max_hp() - tank.hp)
	if top < 1.0 or home_again == 0.0 or a.ammo != 4 or a.state != Aircraft.State.PAD:
		return "after the attack: height %.1f, home after %.1f s, %d rockets" % [top, home_again, a.ammo]
	print("     attack and flight home over 21 tiles: %.1f s" % home_again)
	if World.can_hit(tank.def, tank) == false or not World.can_hit(tank.def, a):
		return "a tank cannot hit an aircraft on the ground"
	# five aircraft, four pads
	var more: Array[Unit] = [a]
	for i in 3:
		more.append(fly(w, "ornithopter", 0, b))
	var last := w.add_aircraft("ornithopter", w.sides[0], b.middle() + Vector2(4, 0))
	last.ammo = 0
	run(w, 12.0)
	if last.home != null or last.ammo > 0 or b.pads.has(null):
		return "the fifth aircraft found a pad"
	w.order_move(more, Vector2i(24, 34))
	run(w, 14.0)
	for x in more + [last]:
		for y in more + [last]:
			if x != y and x.alt > 0.5 and y.alt > 0.5 and x.pos.distance_to(y.pos) < 1.2:
				return "aircraft fly into each other"
	if last.ammo == 0:
		return "the fifth aircraft does not use the free pad"
	if World.can_hit(tank.def, more[0]):
		return "a tank shoots at aircraft"
	# all go home at once, and each reaches its pad
	w.order_land(more, b)
	run(w, 15.0)
	if more.any(func(x): return x.home and x.state != Aircraft.State.PAD):
		return "aircraft block each other over the pads"
	var landed := more.filter(func(x): return x.state == Aircraft.State.PAD).size()
	if landed < 3 or b.pads.count(null) > 0:
		return "only %d aircraft landed" % landed
	# the airfield falls: nobody can reload any more
	w.order_stop(more)
	w.remove_building(b)
	run(w, 4.0)
	if last.state == Aircraft.State.PAD or last.alt < 0.9:
		return "an aircraft stands on a pad that is gone"
	# seven rocket troopers against one ornithopter, seven riflemen, and a rocket post
	for case: Array in [["rocketeer", 7, true], ["rifleman", 7, false]]:
		var v := bare(["i", "k"])
		var q := field(v, 0, Vector2i(5, 24))
		var f := fly(v, "ornithopter", 0, q)
		for i in case[1]:
			put(v, case[0], 1, Vector2i(26 + i % 4 * 2, 25 + i / 4 * 2))
		var prey := put(v, "tank", 1, Vector2i(33, 26))
		v.order_attack([f] as Array[Unit], prey)
		run(v, 14.0)
		if f.alive == case[2]:
			return "%d %s: the ornithopter %s" % [case[1], case[0], "gets away" if f.alive else "is shot down"]
		print("     %d x %s: %s" % [case[1], case[0], "%.0f of 150 health left" % f.hp if f.alive else "shot down"])
	return "pass"


## A carryall shortens long trips, saves harvesters from worms and drops them unharmed.
func test_carryall() -> String:
	var got := []
	for with in [false, true]:
		var w := World.new()
		w.setup(Game.load_map("long_erg"), ["i", "k"], 3000.0, 3)
		var side := w.sides[0]
		var brain := Opponent.new()
		brain.setup(w, side, "normal")
		side.speed = 1.0
		for kind: String in ["power", "refinery", "power", "power"]:
			w.add_building(kind, side, brain._find_place(kind))
		var near: Vector2 = w.buildings.filter(func(b): return b.kind == "refinery")[0].middle()
		for c: Vector2i in w.ember.keys():
			if near.distance_to(Vector2(c)) < 22.0:
				w.ember.erase(c)
		var h := w.add_unit("harvester", side, w.free_cell("harvester", w.buildings[0].door))
		var trips := 0
		if with:
			var b := field(w, 0, brain._find_place("airfield"))
			fly(w, "carryall", 0, b)
		var was := false
		for i in int(300.0 / DT):
			w.step(DT)
			trips += int(h.carried and not was)
			was = h.carried
			if i % 10 == 0 and not h.carried:
				for o in w.units:
					if o != h and Rect2(Art.unit_box(h.kind).position + Iso.to_screen(h.shown), Art.unit_box(h.kind).size).intersects(Rect2(Art.unit_box(o.kind).position + Iso.to_screen(o.shown), Art.unit_box(o.kind).size)):
						return "the harvester was set down on %s" % o.def.name
		got.append(side.stats.mined)
		if with and trips < 4:
			return "only %d trips" % trips
		print("     %s a carryall: %d credits in 5 minutes, %d flights" % ["with" if with else "without", side.stats.mined, trips])
	if got[1] < got[0] * 1.1:
		return "a carryall brings no gain"
	# shot down with its load
	var v := bare(["i", "k"])
	var q := field(v, 0, Vector2i(5, 24))
	var c := fly(v, "carryall", 0, q)
	var u := put(v, "harvester", 0, Vector2i(24, 26))
	c._take_off()
	c.load = u
	u.lift = c
	c.trip = {why = "go", job = "go", goal = Vector2i(40, 26), waited = 0.0, spot = Vector2i(-1, -1)}
	u.carried = true
	u.order = Unit.Order.MOVE
	u.goal = Vector2i(40, 26)
	run(v, 2.0)
	v.hurt(c, 999.0, v.sides[1])
	run(v, 0.2)
	if c.alive or not u.alive or u.carried or absf(u.hp / u.max_hp() - 0.6) > 0.02:
		return "the harvester did not survive the fall damaged"
	# a worm hunts it
	var saved := 0
	for n in 4:
		var x := World.new()
		x.worms_on = true
		x.setup(Game.load_map("long_erg"), ["i", "k"], 3000.0, n)
		var place := x.worm_sand[x.rng.randi() % x.worm_sand.size()]
		var brain := Opponent.new()
		brain.setup(x, x.sides[0], "normal")
		x.add_building("refinery", x.sides[0], brain._find_place("refinery"))
		var s := x.add_unit("harvester", x.sides[0], x.free_cell("harvester", place))
		var y := x.add_aircraft("carryall", x.sides[0], s.pos + Vector2(8, 0))
		y.guard = true
		var worm := x.worms[0]
		worm.pos = s.pos + Vector2(9, 0)
		worm.state = Worm.State.HUNT
		worm.prey = s
		worm.clock = 40.0
		run(x, 25.0)
		saved += int(s.alive)
	print("     saved from the worm: %d of 4" % saved)
	return "pass" if saved >= 3 else "only %d of 4 harvesters saved from a worm" % saved


func bare(houses: Array) -> World:
	var w := World.new()
	w.setup(map, houses, 0.0, 3)
	w.units.clear()
	return w


func put(w: World, kind: String, side: int, at: Vector2i) -> Unit:
	return w.add_unit(kind, w.sides[side], w.free_cell(kind, at))


func run(w: World, seconds: float) -> void:
	for i in int(seconds / DT):
		w.step(DT)


## Two computer players fight each other for up to 20 minutes.
## Fog of war: who sees what, what is remembered, and computer players that have to find each other first.
func test_fog() -> String:
	var w := World.new()
	w.sight.on = true
	w.setup(map, ["v", "k"], 2000.0, 1)
	var me := w.sides[0]
	var foe := w.sides[1]
	var yard: Building = w.buildings.filter(func(b): return b.side == foe)[0]
	if w.sight.knows(me, yard) or not w.sight.sees(me, w.buildings[0].cell) or w.sight.uncovered(me, yard.cell):
		return "the start is not dark"
	var guard := w.units.filter(func(u): return u.side == foe and u.def.foot)[0] as Unit
	if w.seen(guard, me):
		return "a unit in the dark is seen"
	var eye := w.add_unit("rifleman", me, w.free_cell("rifleman", yard.cell + Vector2i(6, 1)))
	eye.hp = 90000.0
	_run(w, 0.5)
	if not w.sight.knows(me, yard) or not w.sight.uncovered(me, yard.cell):
		return "a scout finds nothing"
	w._take_away(eye)
	_run(w, 2.6)
	if w.sight.sees(me, yard.cell) or not w.sight.uncovered(me, yard.cell) or not w.sight.knows(me, yard):
		return "what was seen once is not remembered"
	var hut := w.add_building("power", foe, yard.cell + Vector2i(0, 5))
	_run(w, 0.5)
	if w.sight.knows(me, hut) or w.sight.enemy_buildings(me).size() != 1:
		return "a new building in the dark is known"
	hut.known_by[me] = true
	w.remove_building(hut)
	if w.sight.enemy_buildings(me).size() != 2:
		return "a building that fell in the dark is forgotten at once"
	# a shot out of the dark gives the shooter away for a moment
	var mine := w.units.filter(func(u): return u.side == me and u.def.foot)[0] as Unit
	w._shoot(foe, guard.pos, mine, guard.def, 14.0, 0.2, guard)
	_run(w, 0.3)
	if not w.seen(guard, me):
		return "a shot does not give the shooter away"
	_run(w, 3.0)
	if w.seen(guard, me):
		return "the flash never fades"
	# the Face Dancer in a radar lends their eyes for half a minute
	var post := w.add_building("radar", foe, yard.cell + Vector2i(0, 5))
	post.known_by[me] = true
	var d := w.add_unit("dancer", me, w.free_cell("dancer", post.cell + Vector2i(-1, 1)))
	w.heroes._enter(d, post)
	_run(w, 1.0)
	if not w.seen(guard, me) or foe.radar_off > 0.0:
		return "the tapped radar shows nothing"
	_run(w, 32.0)
	if w.sight.spying(me) > 0.0:
		return "the radar stays tapped"
	# Muad'Dib needs ground that was uncovered before
	var f := World.new()
	f.sight.on = true
	f.setup(map, ["t", "k"], 2000.0, 1)
	var u := f.add_unit("muaddib", f.sides[0], f.free_cell("muaddib", f.buildings[0].door))
	var dark := Vector2i(-1, -1)
	for c in World.tiles_of(Rect2i(0, 0, f.size, f.size)):
		if f.open_sand(c) and not f.sight.uncovered(f.sides[0], c):
			dark = c
			break
	if f.heroes.why_not(u, dark) != "Choose sand you have explored":
		return "a worm can be called into the unknown"
	# two computer players in the dark
	w = World.new()
	w.sight.on = true
	w.setup(map, ["i", "t"], 2000.0, 4)
	var a := Opponent.new()
	var b := Opponent.new()
	a.setup(w, w.sides[0], "easy")
	b.setup(w, w.sides[1], "hard")
	var met := 0.0
	var began := Time.get_ticks_msec()
	for i in int(1500 / DT):
		w.step(DT)
		a.step(DT)
		b.step(DT)
		if met == 0.0 and w.sight.enemy_buildings(w.sides[1]).size() > 0:
			met = w.time
		if i % 30 == 0:
			var o := overlap(w)
			if o != "":
				return "%s after %.0f s" % [o, w.time]
		if w.over:
			break
	print("     found the enemy after %.0f s, %s after %.0f s, %.2f ms a step" % [met, "won" if w.over else "not over", w.time, (Time.get_ticks_msec() - began) / (w.time / DT)])
	return "pass" if w.over and met > 0.0 else "nobody won in the dark"


func _run(w: World, seconds: float) -> void:
	for i in int(seconds / DT):
		w.step(DT)


func test_battle() -> String:
	var w := world(4, 2000.0)
	var a := Opponent.new()
	var b := Opponent.new()
	a.setup(w, w.sides[0], "easy")
	b.setup(w, w.sides[1], "hard")
	var most := 0
	for i in int(1200 / DT):
		w.step(DT)
		a.step(DT)
		b.step(DT)
		most = maxi(most, w.units.size())
		if i % 15 == 0:
			var o := overlap(w)
			if o != "":
				return "%s after %.0f s" % [o, w.time]
		if w.over:
			break
	print("     %.0f s, up to %d units, lost %d and %d, winner %s" % [w.time, most, w.sides[0].stats.lost, w.sides[1].stats.lost, "yes" if w.over else "none"])
	return "pass" if w.over else "nobody won"


## Every start place of the large maps must be good for a base that earns money, and connected to the others.
## MAP=name in the environment tests one map only, so several can run side by side. FOG=1 plays it with fog of war.
func test_large() -> String:
	var one := OS.get_environment("MAP")
	var found := ""
	for id: String in Menu.MAPS:
		if id == Menu.FIRST or (one != "" and id != one):
			continue
		var m := Game.load_map(id)
		var n: int = m.start.size()
		for first in range(0, n, 4):
			var r := large(m, range(4).map(func(i): return (first + i) % n))
			if r != "pass":
				found = "%s: %s" % [m.title, r]
				print("     ", found)
	return "pass" if found == "" else found


func large(m: Dictionary, places: Array) -> String:
	var w := World.new()
	w.sight.on = OS.get_environment("FOG") != ""
	w.setup(m, ["t", "k", "i", "v"], 2000.0, 3, places)
	var built := [["yard"], ["yard"], ["yard"], ["yard"]]        # also what was lost again in battle
	w.building_added.connect(func(b): built[b.side.index].append(b.kind))
	var players: Array[Opponent] = []
	for s in w.sides:
		var p := Opponent.new()
		p.setup(w, s, "normal")
		p.next_wave = 362.0                # no raids before the bases are checked
		players.append(p)
	for i in 4:
		var way: Array[Vector2i] = w.navs["harvester"].path(w.buildings[i].door, w.buildings[(i + 1) % 4].door)
		if way.is_empty() or way[-1] != w.buildings[(i + 1) % 4].door:
			return "no way from start %d to %d" % [places[i], places[(i + 1) % 4]]
	var began := Time.get_ticks_msec()
	var slowest := 0
	for i in int(420 / DT):
		var t := Time.get_ticks_usec()
		w.step(DT)
		for p in players:
			if not p.side.beaten:
				p.step(DT)
		slowest = maxi(slowest, Time.get_ticks_usec() - t)
		if i % 30 == 0:
			var o := overlap(w)
			if o != "":
				return "%s after %.0f s" % [o, w.time]
		if i == int(300 / DT) or i == int(360 / DT):
			for s in w.sides:
				var kinds: Array = built[s.index]
				if not ("refinery" in kinds and "works" in kinds and (i < int(360 / DT) or "radar" in kinds)):
					return "start %d has only %s" % [places[s.index], kinds]
				if s.stats.mined < 1400:
					return "start %d earned only %d" % [places[s.index], s.stats.mined]
	for s in w.sides:
		if Catalog.paves(s.house) and w.concrete.values().count(s) < 20:
			return "%s paved only %d tiles" % [s.house, w.concrete.values().count(s)]
	print("     %s %s: income %s, %d units, %.1f ms a step, slowest %.0f ms" % [m.title, places, w.sides.map(func(s): return int(s.stats.mined)), w.units.size(), (Time.get_ticks_msec() - began) / (420 / DT), slowest / 1000.0])
	return "pass"
