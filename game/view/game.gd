class_name Game
extends Node2D
## One battle: runs the rules, shows them, and turns clicks into orders.

signal quit_to_menu
signal restart

var sound: Sound
var world := World.new()
var me: Side
var rivals: Array[Opponent] = []
var level := "normal"
var houses := ["t", "k"]
var map_name := "twin_plateaus"
var worms := true
var fog := false                       ## fog of war
var demo := false                      ## plays by itself behind the main menu
var wind := Wind.new()
var worm_views: Array[WormView] = []

var camera := ViewCamera.new()
var ground := Ground.new()
var low := Node2D.new()               ## things lying on the ground
var actors := Node2D.new()
var high := Node2D.new()
var marks := Marks.new()
var hud: Hud
var unit_views := {}
var building_views := {}
var ghost_views := {}                  ## buildings that fell where the player could not see it
var fog_view: FogView

var selected: Array[Unit] = []
var chosen: Building
var placing := ""
var tool := ""                         ## "attack", "sell" or "repair"
var drag_from := Vector2.INF
var drag_to := Vector2.INF
var _drag_at := Vector2.ZERO            ## the same corner in window pixels, so the box follows when the map scrolls
var hovered: RefCounted
var groups := {}
var site := Vector2i(-99, -99)         ## chosen place that own units are still clearing
var site_wait := 0.0
var _smoke := 0.0
var scars := Scars.new()
var dust := Dust.new()
var powers := Powers.new()
var _alarm := -99.0
var _low := false
var _broke := false
var _last_click := -9.0
var _last_what: RefCounted
var _last_at := Vector2.ZERO
var _last_group := [-1, -9.0]
const FLASH := {"bullet": 0.55, "shell": 1.15, "rocket": 0.9, "siege": 1.3, "plasma": 1.3, "gas": 0.8}
const BANG := {"bullet": "shotrifle", "shell": "shotcannon", "rocket": "shotrocket", "siege": "shotrocket", "plasma": "shotplasma", "sonic": "shotsonic", "gas": "shotgas", "blade": "shotblade", "dart": "shotdart"}


func configure(house: String, enemies: Array, level_name: String, map_id: String, with_worms := true, with_fog := false) -> void:
	worms = with_worms
	fog = with_fog
	houses = [house] + enemies
	level = level_name
	map_name = map_id


static func load_map(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/%s.json" % id))


## Two houses take the first two places. On larger maps everyone gets a random one, spread out.
static func start_places(map: Dictionary, houses_count: int) -> Array:
	var all := range(map.start.size())
	if all.size() <= 2:
		return all
	var at := func(i: int) -> Vector2: return Vector2(map.start[i][0], map.start[i][1])
	var picked := [all.pick_random()]
	while picked.size() < houses_count:
		var rest := all.filter(func(i): return not i in picked)
		var room := func(i: int) -> float: return picked.map(func(p): return at.call(p).distance_to(at.call(i))).min()
		rest.sort_custom(func(a, b): return room.call(a) > room.call(b))
		picked.append(rest[0])
	return picked


func _ready() -> void:
	world.unit_added.connect(_on_unit)
	world.unit_removed.connect(_on_unit_gone)
	world.building_added.connect(_on_building)
	world.building_removed.connect(_on_building_gone)
	world.fired.connect(_on_fired)
	world.landed.connect(_on_landed)
	world.notice.connect(func(s: Side, text: String, snd: String):
		if s == me:
			hud.say(text)
			if snd.begins_with("say:"):
				sound.report(snd.substr(4), 8.0)
			else:
				sound.play(snd))
	world.under_attack.connect(_on_attacked)
	world.finished.connect(_on_finished)
	world.defeated.connect(func(s: Side): 
		hud.say("%s is defeated" % Catalog.HOUSES[s.house].name, 8.0)
		if s != me:
			sound.report("enemy_beaten"))
	var map := load_map(map_name)
	ground.setup(map)
	add_child(ground)
	low.z_index = -50
	add_child(low)
	actors.y_sort_enabled = true
	add_child(actors)
	high.z_index = 50
	add_child(high)
	var flying := Shots.new()
	flying.world = world
	flying.game = self
	flying.trail = high
	flying.z_index = 45
	add_child(flying)
	marks.game = self
	marks.z_index = 60
	add_child(marks)
	var shadows := Shadows.new()
	shadows.game = self
	add_child(shadows)
	var rings := Rings.new()
	rings.game = self
	rings.z_index = -40
	add_child(rings)
	hud = Hud.new()
	hud.game = self
	world.worms_on = worms
	world.sight.on = fog and not demo
	world.setup(map, houses, 2500.0, randi(), start_places(map, houses.size()))
	me = world.sides[0]
	if "k" in houses:
		Art.texture("effects/devastator_blast")       # large, so it is loaded before the battle
	for v: UnitView in unit_views.values():
		v.player = me
		if not world.seen(v.unit, me):
			v.modulate.a = 0.0
	me.human = true
	for s in world.enemies_of(me):
		var rival := Opponent.new()
		rival.setup(world, s, level)
		rivals.append(rival)
	add_child(hud)
	if demo:
		_set_up_demo()
	var field := EmberField.new()
	field.setup(world, camera)
	add_child(field)
	move_child(field, 1)
	var floor_ := Concrete.new()
	floor_.setup(world, me)
	add_child(floor_)
	scars.world = world
	add_child(scars)
	dust.z_index = -48
	add_child(dust)
	var tracks := Tracks.new()
	tracks.game = self
	add_child(tracks)
	for w in world.worms:
		var v := WormView.new()
		v.setup(w, self)
		actors.add_child(v)
		worm_views.append(v)
	world.wormsign.connect(_on_wormsign)
	world.turned.connect(_on_turned)
	world.thumped.connect(func(u: Unit):
		sound.play("thump", _far(u.pos))
		if sees(u.pos):
			low.add_child(Fx.make("thump", Iso.to_screen(u.pos) + unit_views[u].set_down())))
	world.upgraded.connect(_on_upgraded)
	powers.game = self
	add_child(powers)
	world.hero_came.connect(_on_hero)
	world.worm_called.connect(_on_worm_called)
	world.leapt.connect(func(u: Unit):
		sound.play("leap", _far(u.pos))
		if not sees(u.pos):
			return
		unit_views[u].pose(Heroes.LEAP * 0.6)
		_effect("leap_streak", Iso.to_screen(u.pos), (Iso.center(u.leap.to) - u.pos).angle())
		high.add_child(Fx.make("dust", Iso.to_screen(u.pos), 0.5, 16.0)))
	world.struck.connect(func(u: Unit, prey: Unit):
		if not sees(u.pos):
			return
		var at := Iso.to_screen(prey.shown if prey.alive else u.pos)
		_effect("leap_slash", at - Vector2(0, 14), u.facing)
		low.add_child(Fx.light(at, 220.0, 0.3))
		high.add_child(Fx.make("dust", Iso.to_screen(u.pos), 0.45, 16.0))
		sound.play("shotblade", _far(u.pos)))
	world.shielded.connect(func(u: Unit):
		unit_views[u].pose(u.def.traits.shield_seconds - 1.0)
		sound.play("shieldup", _far(u.pos))
		if worms and not world.worms.is_empty() and u.side == me and world.on_sand(u.cell):
			hud.say("A shield on the sand calls the worms", 4.0, true))
	world.masked.connect(func(u: Unit):
		if u.side == me or (u.guise.is_empty() and sees(u.pos)):
			unit_views[u].pose(0.0)
			_effect("disguise", Iso.to_screen(u.shown))
			sound.play("shimmer", _far(u.pos)))
	world.sneaked.connect(func(u: Unit, b: Building):
		if u.side == me or (u.hideout == null and sees(u.pos)):
			high.add_child(Fx.make("puff", Iso.to_screen(u.pos) - Vector2(0, 16), 1.2, 14.0))
		if b.side == me:
			hud.map_ping(b.middle()))
	world.worm_strikes.connect(func(w: Worm): sound.play("wormroar", _far(w.pos)))
	wind.setup(world, camera)
	add_child(wind)
	for c: Vector2i in world.spires:
		var s := Sprite2D.new()
		s.texture = Art.texture("effects/spire%d" % world.spires[c])
		s.centered = false
		var d: Dictionary = Art.all().spires[str(world.spires[c])]
		s.position = Iso.center_on_screen(c)
		s.scale = Vector2(0.5, 0.5)
		s.offset = -Vector2(d.foot[0], d.foot[1]) * 2.0
		actors.add_child(s)
	for p in world.props:
		var d: Dictionary = Art.all().props[p.name]
		for part: String in ["shadow", "picture"]:
			if not d.has(part):
				continue
			var s := Sprite2D.new()
			s.texture = Art.texture("props/" + d[part].file)
			s.centered = false
			s.position = p.middle
			s.scale = Vector2(0.5, 0.5)
			s.offset = -Vector2(d[part].at[0], d[part].at[1])
			if part == "shadow" or p.flat:
				s.z_index = -86 if part == "picture" else -87
			actors.add_child(s)
	if world.sight.on:
		fog_view = FogView.new()
		fog_view.setup(world, me)
		add_child(fog_view)
		world.sight.looked.connect(func(s: Side):
			if s == me:
				_remember())
		_remember()
	camera.map_size = world.size
	camera.side_space = 0.0 if demo else Hud.WIDTH
	add_child(camera)
	camera.make_current()
	for b in world.buildings:
		if b.side == me:
			camera.look_at_tile(b.middle() + Vector2(1, 0))
	ground.show_area(camera.area(), true)
	hud.say("Destroy every %s building" % (Catalog.HOUSES[houses[1]].name if houses.size() == 2 else "enemy"), 9.0)


## A finished base with a small army, and a computer player for every house.
func _set_up_demo() -> void:
	hud.visible = false
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	set_process_unhandled_input(false)
	marks.visible = false
	camera.edges = false
	me.human = false
	me.credits = 6000.0
	var brain := Opponent.new()
	brain.setup(world, me, level)
	brain.next_wave = 9999.0
	rivals.append(brain)
	for kind: String in ["power", "refinery", "power", "barracks", "works", "radar", "rocket_post", "power"]:
		var at := brain._find_place(kind)
		if at.x < 0:
			continue
		if Catalog.paves(me.house):
			world._pave(me, World.core_of(kind, at))
		world.add_building(kind, me, at).age = 60.0
	for kind: String in Catalog.units(me.house):
		if kind in ["harvester", "thumper", "saboteur"] or Catalog.flies(kind, me.house):
			continue
		var cell := world.free_cell(kind, world.buildings[0].door + Vector2i(1, 4))
		if cell.x >= 0:
			world.add_unit(kind, me, cell)


func _physics_process(dt: float) -> void:
	if world.over:
		return
	world.step(dt)
	for rival in rivals:
		if not rival.side.beaten:
			rival.step(dt)


func _process(dt: float) -> void:
	if Wind.on:
		sound.wind(wind.strength)
	ground.show_area(camera.area())
	_wait_for_site(dt)
	_watch_base()
	if drag_from != Vector2.INF:
		drag_to = _on_map(_drag_at)
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):      # let go while the game was paused
			drag_from = Vector2.INF
	selected = selected.filter(func(u): return u.alive and u.side == me)
	if chosen and not chosen.alive:
		chosen = null
	if placing != "" and (me.lines["yard"].is_empty() or not me.lines["yard"][0].ready):
		placing = ""
	hovered = null if demo else _under(get_global_mouse_position()) if not hud.covers(get_viewport().get_mouse_position()) else null
	if not demo:
		Pointer.show(_pointer())
	_smoke -= dt
	if _smoke <= 0.0:
		_smoke = 0.35
		for u in world.units:
			if u.job == "fill" and u.kind == "harvester" and sees(u.pos):
				for k in 4:
					dust.puff(Iso.to_screen(u.at() + Vector2.from_angle(u.facing + randf_range(-0.7, 0.7)) * 0.55), Vector2(randf_range(-16, 16), randf_range(-26, -8)), randf_range(22, 40), 1.2, Color(0.95, 0.52, 0.22))


# ---------------------------------------------------------------- what the rules report

## Can the player see this place right now?
func sees(p: Vector2) -> bool:
	return me == null or world.sight.sees_at(me, p)


## Buildings are shown as they were when they were last seen.
func _remember() -> void:
	for b: Building in building_views.keys():
		var v: BuildingView = building_views[b]
		var now := world.sight.sees_building(me, b)
		v.visible = world.sight.knows(me, b)
		v.harm.visible = v.harm.visible and now
		v.harm.set_process(now)
		if now and v.name_ != Art.of(b):           # grew in the meantime
			_renew(b)
		elif now != v.is_processing():
			v.set_process(now)
			v.queue_redraw()
	for b: Building in ghost_views.keys():
		if not world.sight.on or not b in world.sight.ghosts[me.index]:
			ghost_views[b].queue_free()
			ghost_views.erase(b)


## How far off screen something happens: 0 in view, 1 too far to hear. Nothing is heard from the dark.
func _far(p: Vector2) -> float:
	if not sees(p):
		return 1.0
	var a := camera.area()
	var s := Iso.to_screen(p)
	return clampf(s.distance_to(s.clamp(a.position, a.end)) / 1400.0, 0.0, 1.0)


func _on_unit(u: Unit) -> void:
	var v: UnitView = AirView.new() if u is Aircraft else UnitView.new()
	v.player = me
	v.game = self
	v.setup(u)
	unit_views[u] = v
	actors.add_child(v)
	if me and not world.seen(u, me):
		v.modulate.a = 0.0
	if u.side == me and world.time > 0.0:
		sound.play("creditup")


func _on_wormsign(w: Worm, prey: Unit) -> void:
	sound.play("wormsign", _far(w.pos))
	if prey.planted > 0.0:
		if prey.side == me:
			hud.say("A worm follows your thumper. Get your own units off the sand", 6.0)
		return
	if prey.side == me:
		hud.say("Wormsign! Get your %s onto rock" % prey.def.name, 6.0, true)
		sound.play("wormsign", 0.15, 2.0)
		sound.report("wormsign", 10.0)
		hud.radar.ping = prey.pos
		hud.radar.ping_age = 0.0


## A picture of a hero's power that plays once. `facing` picks the direction if the sheet has any.
func _effect(title: String, at: Vector2, facing := INF) -> void:
	if not Art.all().effects.has(title):
		return
	var f := Fx.make(title, at)
	var ways := int(Art.all().effects[title].get("facings", 1))
	if ways > 1 and facing != INF:
		@warning_ignore("integer_division")
		f.count = f.count / ways
		f.from = UnitView.frame_of(facing, ways) * f.count
	high.add_child(f)


func _on_hero(u: Unit) -> void:
	if world.time <= 0.0:
		return
	if u.side == me:
		hud.say("%s has joined you. Press Q to use the power" % u.def.name, 7.0)
		sound.report("hero_ready")
	else:
		hud.say("%s fights for %s" % [u.def.name, Catalog.HOUSES[u.side.house].name], 7.0, true)
		sound.report("hero_enemy")


func _on_worm_called(w: Worm) -> void:
	var v := WormView.new()
	v.setup(w, self)
	actors.add_child(v)
	for u in world.units:
		if Heroes.is_hero(u) and u.side == w.caller:
			unit_views[u].pose(w.clock - 0.5)
	sound.play("wormsign", _far(w.pos))
	if w.caller != me and world.units.any(func(u): return u.side == me and not u.carried and u.pos.distance_to(w.pos) < w.wide + 0.5):
		hud.say("A worm is coming up. Leave the marked sand", 4.0, true)
		sound.report("wormsign", 10.0)
		hud.map_ping(w.pos)


func _on_turned(u: Unit) -> void:
	var at := Iso.to_screen(u.shown)
	if sees(u.pos):
		high.add_child(Fx.ring(at - Vector2(0, 14), 90.0, 0.7, Color(0.55, 1.0, 0.35)))
	if u.side == me and u.owner != me:
		hud.say("%s under your command for %d seconds" % [u.def.name, roundi(u.gassed)], 4.0)
	elif u.side == me:
		hud.say("%s is yours again" % u.def.name, 3.0)


## The yard gets its new picture behind a cloud of dust.
func _on_upgraded(side: Side) -> void:
	for b in world.buildings:
		if b.side == side and b.kind == "yard" and world.sight.sees_building(me, b):
			_renew(b)
			for i in 5:
				var d := Fx.make("dust", b.bounds.position + Vector2(randf_range(0.15, 0.85), randf_range(0.45, 0.95)) * b.bounds.size, 1.6, randf_range(11.0, 14.0))
				d.modulate.a = 0.85
				high.add_child(d)
			sound.play("buildingslam", _far(b.middle()))
	if side != me and not world.sight.on:
		hud.say("%s has a Construction Yard of level %d" % [Catalog.HOUSES[side.house].name, side.level], 5.0)


## A new picture for a building that has changed.
func _renew(b: Building) -> void:
	building_views[b].queue_free()
	_show_building(b)


func _show_building(b: Building) -> void:
	var v := BuildingView.new()
	v.setup(b, self)
	building_views[b] = v
	actors.add_child(v)
	v.harm.setup(b)
	high.add_child(v.harm)
	v.tree_exiting.connect(v.harm.queue_free)
	if me:
		v.visible = world.sight.knows(me, b)


func _on_unit_gone(u: Unit) -> void:
	var v: UnitView = unit_views[u]
	unit_views.erase(u)
	if Heroes.is_hero(u) and not world.over:
		hud.say("%s has fallen" % u.def.name, 6.0, u.side == me)
		if u.side == me:
			sound.report("hero_lost")
	if u.side != me and u.owner != me and not world.seen(u, me):
		v.queue_free()
		return
	if u is Aircraft:
		var at: Vector2 = v.middle_on_screen()
		high.add_child(Fx.make("booml", at + Vector2(0, 10), 1.45, randf_range(18.0, 22.0)))
		for i in 4:                              # pieces fall to the ground
			var down := Iso.to_screen(u.shown) + Vector2(randf_range(-60, 60), randf_range(-26, 26))
			get_tree().create_timer(0.25 + 0.12 * i, false).timeout.connect(func():
				high.add_child(Fx.make("booms", down, randf_range(0.8, 1.3))))
		scars.burn(u.pos)
		sound.play("boomlarge", _far(u.pos))
		if u.side == me:
			sound.report("unit_lost", 10.0)
		v.queue_free()
		return
	if u.def.traits.has("calls_worm") and u.planted <= 0.0 and u.hp > 0.0 and not u.swallowed:       # it has run down
		v.sink()
		return
	if u.def.weapon == "charge" and u.hp > 0.0:         # went off in a building
		high.add_child(Fx.make("booml", Iso.to_screen(u.shown) - Vector2(0, 20), 1.5, 18.0))
		sound.play("boomlarge", _far(u.pos))
		v.queue_free()
		return
	if u.swallowed:
		v.sink()
		return
	var at := Iso.to_screen(u.shown)
	if u.side == me:
		sound.report("unit_lost", 10.0)
	if u.def.foot:
		var finished: bool = v.look.has("fall")
		for part: String in ["fall_shadow", "fall"] if finished else ["body"]:
			var sheet: Array = v.look[part]
			var f := Fx.new()
			f.texture = sheet[0]
			f.size = sheet[1]
			f.offset = sheet[2] / sheet[4]
			f.cols = sheet[3]
			f.zoom = v.art.scale * sheet[4]
			f.from = UnitView.frame_of(u.facing, v.steps) * int(v.art.fall) if finished else 72
			f.count = int(v.art.fall) if finished else 6
			f.rate = 12.0
			f.linger = 5.0
			f.position = at
			if part == "fall_shadow":
				f.self_modulate.a = 0.5
			low.add_child(f)
		sound.play("infdie", _far(u.pos))
	else:
		if u.def.traits.has("blast_radius"):
			high.add_child(Fx.make("devastator_blast", at))
			low.add_child(Fx.light(at, 900.0, 0.9))
			low.add_child(Fx.make("thump", at, 2.0))
		else:
			high.add_child(Fx.make("booml", at + Vector2(0, 10), 1.45, randf_range(18.0, 22.0)))
			low.add_child(Fx.light(at, 420.0, 0.5))
		scars.burn(u.pos)
		sound.play("boomlarge", _far(u.pos))
	v.queue_free()


func _on_building(b: Building) -> void:
	_show_building(b)
	if b.kind == "airfield":              # large pictures, loaded in the background before the first aircraft is ready
		for kind: String in Catalog.units(b.side.house):
			for part: String in Art.aircraft(b.side.house, kind).get("sheets", {}) if Catalog.flies(kind, b.side.house) else {}:
				var path := "units/%s_%s_%s" % [b.side.house, kind, part]
				ResourceLoader.load_threaded_request("res://art/%s.png" % path)
				get_tree().create_timer(3.0, false).timeout.connect(func(): Art.texture(path))
	if world.time > 0.0:
		get_tree().create_timer(0.3, false).timeout.connect(func(): _raise_dust(b))
		if b.side == me:
			sound.play("buildingslam")
			get_tree().create_timer(0.8, false).timeout.connect(func(): sound.play("buildingslam", 0.45))


## The floor plates of an unfolding building hit the ground.
func _raise_dust(b: Building) -> void:
	if not b in world.buildings or not world.sight.sees_building(me, b):
		return
	var c := Vector2(b.cell)
	var f := Vector2(b.def.foot)
	for p: Vector2 in [Vector2(f.x * 0.45, f.y + 0.1), Vector2(f.x + 0.1, f.y * 0.45), Vector2(f.x, f.y)]:
		var d := Fx.make("dust", Iso.to_screen(c + p), 0.55 + 0.3 * f.x, randf_range(11.0, 14.0))
		d.modulate.a = 0.8
		high.add_child(d)


func _on_building_gone(b: Building, sold: bool) -> void:
	var v: BuildingView = building_views[b]
	building_views.erase(b)
	if not world.sight.sees_building(me, b):      # the player still believes that it stands
		if world.sight.knows(me, b):
			ghost_views[b] = v
			v.harm.visible = false
			v.harm.set_process(false)
			v.set_process(false)
		else:
			v.queue_free()
		return
	v.queue_free()
	if sold:
		sound.play("creditdown")
		return
	for i in b.def.foot.x * b.def.foot.y + 1:
		var at := b.bounds.position + Vector2(randf_range(0.15, 0.85), randf_range(0.3, 0.9)) * b.bounds.size
		var f := Fx.make("booml", at, randf_range(1.3, 2.2), randf_range(14.0, 21.0))
		high.add_child(f)
	low.add_child(Fx.light(Iso.to_screen(b.middle()), 900.0, 0.8))
	scars.wreck(b)
	sound.play("boomlarge", _far(b.middle()))
	if b.side == me:
		hud.say("%s destroyed" % b.def.name, 4.0, true)
		sound.report("building_lost")
	else:
		hud.say("%s %s destroyed" % [Catalog.HOUSES[b.side.house].name, b.def.name])
		sound.report("enemy_building", 12.0)


func _on_fired(from: Vector2, s: Dictionary) -> void:
	var at := Iso.to_screen(from) - Vector2(0, s.height)
	if s.by is Unit and unit_views.has(s.by):
		var tip: Vector2 = unit_views[s.by].muzzle()
		if tip != Vector2.INF:
			s.shift = Iso.to_screen(s.by.at()) + tip - at       # the shot starts at the barrel's tip
			at += s.shift
	if FLASH.has(s.kind) and sees(from):
		high.add_child(Fx.make("flash", at, FLASH[s.kind]))
	sound.play(BANG[s.kind], _far(from))


func _on_landed(s: Dictionary) -> void:
	if not sees(s.to):
		return
	var at := Iso.to_screen(s.to) - Vector2(0, s.top)
	if s.has("blocked"):
		powers.hit(s.to)
		sound.play("shieldhit", _far(s.to))
		return
	if s.kind == "sonic":
		return
	if s.kind == "blade":
		high.add_child(Fx.make("puff", at, 0.5, 26.0))
		return
	if s.kind == "gas":
		high.add_child(Fx.make("gas_cloud", at + Vector2(0, 8)))
		sound.play("gas", _far(s.to))
		return
	if s.kind == "plasma":
		high.add_child(Fx.make("plasma_hit", at + Vector2(0, 8)))
		low.add_child(Fx.light(at, 260.0, 0.35))
		sound.play("boomsmall", _far(s.to))
		scars.hit(s.to)
		return
	if s.kind in ["bullet", "dart"]:
		high.add_child(Fx.make("puff", at + Vector2(randf_range(-8, 8), randf_range(-6, 6)), 0.6, 24.0))
	else:
		high.add_child(Fx.make("booms", at + Vector2(0, 8), {"shell": 1.1, "siege": 1.8, "plasma": 1.7}.get(s.kind, 1.35)))
		low.add_child(Fx.light(at, 190.0, 0.25))
		sound.play("boomsmall", _far(s.to))
		if randf() < 0.3 and not s.target is Aircraft:
			scars.hit(s.to)


func _on_attacked(side: Side, where: Vector2) -> void:
	if side == me and world.time - _alarm > 12.0 and _far(where) > 0.0:
		_alarm = world.time
		hud.say("Under attack", 4.0, true)
		sound.report("harvester_attacked" if world.units.any(func(u): return u.kind == "harvester" and u.side == me and u.pos == where) else "base_attacked")
		hud.map_ping(where)


func _on_finished(winner: Side) -> void:
	if demo:
		return
	placing = ""
	tool = ""
	if world.sight.on:
		world.sight.on = false
		_remember()
	get_tree().create_timer(1.5).timeout.connect(func(): hud.show_end(winner == me); sound.report("won" if winner == me else "lost"))


# ---------------------------------------------------------------- the player

func mouse_tile() -> Vector2i:
	return Vector2i(Iso.to_grid(get_global_mouse_position()).floor())


func placing_cell() -> Vector2i:
	var foot: Vector2i = Catalog.info(placing).foot
	return Vector2i((Iso.to_grid(get_global_mouse_position()) - Vector2(foot) / 2.0).round())


## The unit or building whose picture is under a point on the ground.
func _under(p: Vector2) -> RefCounted:
	var best: RefCounted = null
	var best_d := INF
	for a in world.air:
		if not world.seen(a, me):
			continue
		var b := Art.unit_box(a.kind)
		var r := Rect2(b.position + unit_views[a].middle_on_screen(), b.size)
		if r.has_point(p) and r.get_center().distance_to(p) < best_d:
			best = a
			best_d = r.get_center().distance_to(p)
	if best:
		return best
	for u in world.units:
		if u.carried or not world.seen(u, me):
			continue
		var b := Art.unit_box(u.kind)
		var r := Rect2(b.position + Iso.to_screen(u.shown), b.size)
		if r.has_point(p) and r.get_center().distance_to(p) < best_d:
			best = u
			best_d = r.get_center().distance_to(p)
	if best:
		return best
	for b: Building in building_views.keys() + ghost_views.keys():
		if b.bounds.has_point(p) and world.sight.knows(me, b):
			for s in b.strips:
				if s.has_point(p):
					return b
	var below: Building = world.taken.get(Vector2i(Iso.to_grid(p).floor()))
	return below if below and world.sight.knows(me, below) else null


## A box that is being drawn hears the mouse first, so it also ends when the button goes up over the side panel.
func _input(e: InputEvent) -> void:
	if drag_from == Vector2.INF:
		return
	if e is InputEventMouseMotion:
		_drag_at = e.position
		drag_to = _on_map(_drag_at)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
		_drag_at = e.position
		drag_to = _on_map(_drag_at)
		if world.over:
			drag_from = Vector2.INF
		else:
			_finish_drag(e.shift_pressed)


func _on_map(p: Vector2) -> Vector2:
	return get_canvas_transform().affine_inverse() * p


func _unhandled_input(e: InputEvent) -> void:
	if world.over:
		return
	if e is InputEventMouseButton:
		var left: bool = e.button_index == MOUSE_BUTTON_LEFT
		var right: bool = e.button_index == MOUSE_BUTTON_RIGHT
		if OS.get_name() == "macOS" and left and e.ctrl_pressed:
			left = false
			right = true
		if right and e.pressed:
			_right_click()
		elif left and e.pressed:
			if placing != "":
				_try_place()
			elif tool != "":
				_use_tool()
			else:
				_drag_at = e.position
				drag_from = _on_map(_drag_at)
				drag_to = drag_from
	elif e is InputEventKey and e.pressed and not e.echo:
		_key(e)


func _key(e: InputEventKey) -> void:
	match e.keycode:
		KEY_ESCAPE:
			if placing != "" or tool != "":
				placing = ""
				tool = ""
			else:
				hud.show_pause()
		KEY_A:
			if not army().is_empty():
				tool = "attack"
		KEY_S:
			world.order_stop(selected)
		KEY_H:
			for b in world.buildings:
				if b.side == me:
					camera.look_at_tile(b.middle())
					break
		KEY_D:
			_plant(selected.filter(func(u): return u.def.traits.has("calls_worm")))
		KEY_Q:
			if not e.is_command_or_control_pressed():
				use_power()
		KEY_F:
			select(world.units.filter(func(u): return u.side == me and u.armed() and not u.carried and u.guise.is_empty()))
	if e.keycode >= KEY_1 and e.keycode <= KEY_9:
		var n := e.keycode - KEY_0
		if e.is_command_or_control_pressed():
			groups[n] = selected.duplicate()
			hud.say("Group %d set" % n)
		elif groups.has(n):
			select(groups[n].filter(func(u): return u.alive and u.side == me))
			var now := Time.get_ticks_msec() / 1000.0
			if _last_group[0] == n and now - _last_group[1] < 0.4 and not selected.is_empty():
				camera.look_at_tile(selected[0].pos)
			_last_group = [n, now]


## The hero's power: at once if it needs no target, otherwise the next click chooses one.
func use_power() -> void:
	var u := world.heroes.living(me)
	if u == null or u.side != me:
		return
	if tool == "power":
		tool = ""
		return
	placing = ""
	if u.hideout or u.wait > 0.0 or not u.guise.is_empty():
		hud.say(world.heroes.why_not(u), 2.5, true)
		return
	if world.heroes.power_of(u) == "shield":
		world.heroes.use(u)
		return
	tool = "power"
	sound.play("menuclick")


func _aim_power() -> void:
	var u := world.heroes.living(me)
	var what := _under(get_global_mouse_position())
	var aim: Variant = mouse_tile() if u and world.heroes.power_of(u) == "call_worm" else what
	var why := world.heroes.use(u, aim) if u else ""
	if why != "":
		hud.say(why, 2.5, true)
		return
	tool = ""
	marks.pulse(Iso.center_on_screen(mouse_tile()), Color(1, 0.8, 0.35))
	_answer("attack")


func _plant(list: Array) -> void:
	for u: Unit in list:
		var why := world.plant(u)
		if why != "":
			hud.say(why, 2.5, true)
			return
		_answer("move")


func army() -> Array[Unit]:
	return selected.filter(func(u): return u.armed())


func select(list: Array) -> void:
	selected.assign(list)
	chosen = null
	if not selected.is_empty():
		_answer("select")


## The kind of unit that is most common in the selection answers.
func _answer(act: String) -> void:
	var count := {"soldier": 0, "vehicle": 0, "harvester": 0}
	for u in selected:
		count["harvester" if u.kind == "harvester" else "soldier" if u.def.foot else "vehicle"] += 1
	var group: String = "vehicle"
	for g: String in count:
		if count[g] > count[group]:
			group = g
	if act == "gather" and count.harvester > 0:
		group = "harvester"
	elif group == "harvester" and act == "attack":
		act = "move"
	sound.reply(me.house, group, act)


## Reports that follow from the state of the base.
func _watch_base() -> void:
	var low := me.low_power()
	if low and not _low:
		sound.report("low_power", 20.0)
	_low = low
	var broke: bool = me.lines.values().any(func(l): return not l.is_empty() and l[0].waiting)
	if broke and not _broke:
		sound.report("no_credits", 30.0)
	_broke = broke


func _finish_drag(add: bool) -> void:
	var r := Rect2(drag_from, Vector2.ZERO).expand(drag_to)
	drag_from = Vector2.INF
	if r.size.length() * camera.zoom.x < 8.0:
		_click(add)
		return
	var found: Array[Unit] = []              # both kinds go in here; a filtered list of aircraft would refuse ground units
	for a in world.air:
		if a.side == me and r.has_point(unit_views[a].middle_on_screen()):
			found.append(a)
	for u in world.units:
		if u.side == me and not u.carried and r.intersects(Rect2(Iso.to_screen(u.pos) - Vector2(12, 22), Vector2(24, 26))):
			found.append(u)
	var fighters := found.filter(func(u): return u.armed())
	if not fighters.is_empty():
		found = fighters
	if add:
		for u in selected:
			if not found.has(u):
				found.append(u)
	select(found)


func _click(add: bool) -> void:
	var what := _under(drag_to)
	var now := Time.get_ticks_msec() / 1000.0
	var twice: bool = not add and now - _last_click < 0.35 and what is Unit and _last_what is Unit and what.kind == _last_what.kind and (what == _last_what or _last_at.distance_to(_drag_at) < 12.0)
	_last_click = now
	_last_what = what
	_last_at = _drag_at
	if what is Unit and what.side == me:
		if not add and selected.size() == 1 and selected[0] == what and what.def.traits.has("calls_worm") and what.planted <= 0.0:
			_plant([what])
		elif twice:
			var a := camera.area()
			select((world.air if what is Aircraft else world.units).filter(func(u): return u.side == me and u.kind == what.kind and a.has_point(Iso.to_screen(u.pos))))
		elif add:
			var list := selected.duplicate()
			if list.has(what):
				list.erase(what)
			else:
				list.append(what)
			select(list)
		else:
			select([what])
	elif what is Building:
		selected.clear()
		chosen = what
		sound.play("menuclick")
		if what.side == me:
			hud.open_tab("units" if what.kind in ["barracks", "works"] else "air" if what.kind == "airfield" else "buildings")
	elif not add:
		selected.clear()
		chosen = null


func _right_click() -> void:
	if placing != "" or tool != "":
		placing = ""
		tool = ""
		return
	order_at(get_global_mouse_position())


func order_at(p: Vector2) -> void:
	var tile := Vector2i(Iso.to_grid(p).floor())
	if selected.is_empty():
		if chosen and chosen.side == me and chosen.kind in ["barracks", "works", "airfield"]:
			chosen.rally = tile
			marks.pulse(Iso.center_on_screen(tile), Color(0.6, 1, 0.6))
		return
	var what := _under(p)
	var act := "move"
	if what is Unit and world.fooled(what, me):        # looks like one of yours, so nobody shoots
		what = null
	if what is Building and not what.alive:             # gone, but nobody has told the player
		world.order_move(selected, tile, true)
		marks.pulse(Iso.to_screen(what.middle()), Color(1, 0.3, 0.2))
		_answer("attack")
		return
	if what and what.side != me:
		act = "attack"
		var group := selected.duplicate()
		for u: Unit in selected:
			if what is Building and world.heroes.power_of(u) == "disguise":
				var why := world.heroes.order_enter(u, what)
				if why != "":
					hud.say(why, 2.5, true)
				group.erase(u)
			elif selected.size() > 1 and not u.guise.is_empty():      # a shot would give the disguise away
				group.erase(u)
		world.order_attack(group, what)
		marks.pulse(Iso.to_screen(what.middle()), Color(1, 0.3, 0.2))
		var others := selected.filter(func(u): return not u.armed())
		if not others.is_empty() and army().is_empty():
			world.order_move(others, tile)
	elif what is Building and what.kind == "airfield" and what.side == me and selected.any(func(u): return u is Aircraft):
		world.order_land(selected, what)
		marks.pulse(Iso.to_screen(what.middle()), Color(0.6, 1, 0.6))
	elif what is Building and what.kind == "refinery" and what.side == me and selected.any(func(u): return u.cargo > 0):
		world.order_unload(selected, what)
	elif world.ember.has(tile) and selected.any(func(u): return u.kind == "harvester"):
		world.order_harvest(selected, tile)
		act = "gather"
		var rest := selected.filter(func(u): return u.kind != "harvester")
		if not rest.is_empty():
			world.order_move(rest, tile)
		marks.pulse(Iso.center_on_screen(tile), Color(1, 0.7, 0.2))
	else:
		world.order_move(selected, tile.clamp(Vector2i.ONE, Vector2i.ONE * (world.size - 2)))
		marks.pulse(Iso.center_on_screen(tile), Color(0.6, 1, 0.6))
	_answer(act)


func _use_tool() -> void:
	var what := _under(get_global_mouse_position())
	match tool:
		"power":
			_aim_power()
		"attack":
			tool = ""
			if what and what.side != me and (what.alive or what is Unit):
				world.order_attack(army(), what)
				marks.pulse(Iso.to_screen(what.middle()), Color(1, 0.3, 0.2))
			else:
				world.order_move(army(), mouse_tile().clamp(Vector2i.ONE, Vector2i.ONE * (world.size - 2)), true)
				marks.pulse(Iso.center_on_screen(mouse_tile()), Color(1, 0.5, 0.2))
			_answer("attack")
		"sell":
			if what is Building and what.side == me:
				hud.say("%s sold" % what.def.name)
				world.sell(what)
				tool = ""
		"repair":
			if what is Building and what.side == me:
				what.repairing = not what.repairing
				sound.play("menuclick")


func _pointer() -> String:
	if world.over or hud.covers(get_viewport().get_mouse_position()):
		return "arrow"
	if tool != "":
		return "attack" if tool == "power" else tool
	if placing != "" or selected.is_empty():
		return "arrow"
	if hovered is Unit and world.fooled(hovered, me):
		return "arrow"
	if hovered and hovered.side != me:
		return "attack" if army().any(func(u): return World.can_hit(u.def, hovered)) else "arrow"
	if hovered is Building and hovered.kind == "refinery" and selected.any(func(u): return u.cargo > 0):
		return "gather"
	if hovered is Building and hovered.kind == "airfield" and selected.any(func(u): return u is Aircraft):
		return "move"
	if hovered:
		return "arrow"
	if world.ember.has(mouse_tile()) and selected.any(func(u): return u.kind == "harvester"):
		return "gather"
	return "move"


func _try_place() -> void:
	var cell := placing_cell()
	var why := world.why_not(placing, me, cell)
	if why == "Units are in the way":
		world.clear_site(me, placing, cell)
		site = cell
		site_wait = 6.0
		hud.say("Clearing the site", 2.0)
		return
	if why != "":
		hud.say(why, 2.5, true)
		return
	if world.place(me, cell):
		if Catalog.SLABS.has(placing):
			sound.play("buildingslam")
		placing = ""


func _wait_for_site(dt: float) -> void:
	if site_wait <= 0.0:
		return
	site_wait -= dt
	if placing == "":
		site_wait = 0.0
	elif world.why_not(placing, me, site, false) != "":
		site_wait = 0.0
	elif world.place(me, site):
		placing = ""
		site_wait = 0.0
	elif site_wait <= 0.0:
		hud.say("Units are in the way", 2.5, true)


## From the build menu.
func pick(kind: String) -> void:
	var line: Array = me.lines[me.line_of(kind)]
	if Catalog.by_yard(kind) and not line.is_empty():
		if line[0].kind == kind and line[0].ready:
			placing = kind
			tool = ""
			sound.play("menuclick")
		else:
			hud.say("Finish or cancel %s first" % Catalog.title(line[0].kind), 2.5, true)
		return
	if world.start(me, kind):
		sound.play("menuclick")
	elif not Catalog.by_yard(kind) and world.missing(me, kind).is_empty() and Catalog.info(kind, me.house).traits.has("hero"):
		var why := world.heroes.why_not_train(me, kind)
		hud.say("%s: %s" % [Catalog.title(kind, me.house), why.to_lower() if why != "" else "already in training"], 2.5, true)


func unpick(kind: String) -> void:
	if me.count(kind) > 0:
		world.cancel(me, kind)
		if placing == kind:
			placing = ""
		sound.play("creditdown")
