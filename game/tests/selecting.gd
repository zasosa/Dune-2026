extends SceneTree
## Selects units in a battle with real mouse and key events, in every way the player has.

var bad := 0
var g: Game


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false      # drawing without a graphics card is too slow for a double-click; nothing here needs it
	change_scene_to_file("res://main.tscn")
	await frames(5)
	current_scene.start("i", 1, "easy", "twin_plateaus", false)
	await frames(10)
	g = current_scene.current
	g.set_physics_process(false)                 # everybody stands still
	g.camera.edges = false
	var w := g.world
	w.units.clear()
	for v in g.unit_views.values():
		v.queue_free()
	g.unit_views.clear()
	var yard: Building = w.buildings.filter(func(b): return b.side == g.me)[0]
	var mine: Array = []
	for kind in ["tank", "tank", "rifleman", "rifleman", "harvester"]:
		mine.append(w.add_unit(kind, g.me, w.free_cell(kind, yard.door + Vector2i(1, 5))))
	var foe := w.add_unit("tank", w.sides[1], w.free_cell("tank", yard.door + Vector2i(1, 5)))
	g.camera.look_at_tile(mine[0].pos)
	await frames(8)
	var tanks := mine.slice(0, 2)
	var men := mine.slice(2, 4)
	var all := box(mine + [foe])

	await drag(all.position, all.end)
	check("box over everything takes the fighters", mine.slice(0, 4))
	await drag(all.end, all.position)
	check("box drawn backwards", mine.slice(0, 4))
	var one := box([mine[4]]).grow(-22)
	await drag(one.position, one.end)
	check("box over a harvester alone", [mine[4]])
	await click(at(tanks[0]))
	check("click", [tanks[0]])
	await wait(0.5)
	await click(at(men[0]), true)
	check("Shift-click adds", [tanks[0], men[0]])
	await click(at(tanks[1]), true)
	check("quick Shift-click on another unit adds too", [tanks[0], men[0], tanks[1]])
	await wait(0.5)
	await click(at(men[0]), true)
	check("Shift-click takes away", tanks)
	await wait(0.5)
	await click(at(men[0]))
	await click(at(men[0]))
	check("double-click takes the same kind", men)
	await wait(0.5)
	await click(at(tanks[0]))
	await click(at(men[0]))
	check("two quick clicks on different units are no double-click", [men[0]])
	await wait(0.5)
	await click(at(tanks[0]))
	await drag(all.position, all.end, true)
	check("box with Shift adds", mine.slice(0, 4))
	await key(KEY_1, true)
	await wait(0.5)
	await click(at(tanks[0]))
	check("click after a group is set", [tanks[0]])
	await key(KEY_1)
	check("number brings the group back", mine.slice(0, 4))
	await click(at(tanks[0]))
	await key(KEY_F)
	check("F takes all fighters", mine.slice(0, 4))
	await wait(0.5)
	await click(at(tanks[0]))
	var panel := Vector2(root.get_visible_rect().size.x - 60, all.end.y)
	await drag(all.position, panel)
	check("box that ends over the side panel", mine.slice(0, 4))
	if g.drag_from != Vector2.INF:
		fail("the box stays on screen after the button is up over the side panel")
	var flyer := w.add_aircraft("ornithopter", g.me, mine[0].pos + Vector2(1, 1))
	flyer.alt = 1.0
	await frames(4)
	all = box(mine + [foe]).grow(60)
	all = all.expand(at(flyer) - Vector2(30, 30))
	await drag(all.position, all.end)
	check("box with an aircraft over the army", mine.slice(0, 4) + [flyer])
	var to := at(mine[0]) + Vector2(-260, 90)
	await move(to)
	await button(to, true, false, MOUSE_BUTTON_RIGHT)
	await button(to, false, false, MOUSE_BUTTON_RIGHT)
	for u in mine.slice(0, 4) + [flyer]:
		if u.order != Unit.Order.MOVE:
			fail("right click on the ground does not move the %s of a mixed group" % u.kind)
	await move(at(foe))
	await button(at(foe), true, false, MOUSE_BUTTON_RIGHT)
	await button(at(foe), false, false, MOUSE_BUTTON_RIGHT)
	for u in mine.slice(0, 4) + [flyer]:
		if u.target != foe:
			fail("right click on an enemy does not send the %s of a mixed group" % u.kind)
	print("ok   selecting" if bad == 0 else "FAIL selecting: %d ways do not work" % bad)
	quit(mini(bad, 1))


func check(what: String, want: Array) -> void:
	if g.selected.size() != want.size() or not want.all(func(u): return g.selected.has(u)):
		fail("%s: selected %s, expected %s" % [what, g.selected.map(func(u): return u.kind), want.map(func(u): return u.kind)])
	else:
		print("     ", what)


func fail(what: String) -> void:
	bad += 1
	print("     WRONG ", what)


## Where a unit is drawn, in window pixels.
func at(u: Unit) -> Vector2:
	var p: Vector2 = g.unit_views[u].middle_on_screen() if u is Aircraft else Iso.to_screen(u.shown) + Art.unit_box(u.kind).get_center()
	return root.get_canvas_transform() * p


func box(list: Array) -> Rect2:
	var r := Rect2(at(list[0]), Vector2.ZERO)
	for u in list:
		r = r.expand(at(u))
	return r.grow(40)


func move(p: Vector2, held := false) -> void:
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	m.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	if DisplayServer.get_name() != "headless":
		root.warp_mouse(p)
	Input.parse_input_event(m)
	await frames(2)


func button(p: Vector2, down: bool, shift := false, which := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.button_mask = (1 << (which - 1)) if down else 0
	e.position = p
	e.global_position = p
	e.pressed = down
	e.shift_pressed = shift
	Input.parse_input_event(e)
	await frames(2)


func click(p: Vector2, shift := false) -> void:
	await move(p)
	await button(p, true, shift)
	await button(p, false, shift)


func drag(a: Vector2, b: Vector2, shift := false) -> void:
	await move(a)
	await button(a, true, shift)
	for i in range(1, 5):
		await move(a.lerp(b, i / 4.0), true)
	await button(b, false, shift)


func key(k: Key, command := false) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		e.ctrl_pressed = command and OS.get_name() != "macOS"
		e.meta_pressed = command and OS.get_name() == "macOS"
		Input.parse_input_event(e)
		await frames(2)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout
