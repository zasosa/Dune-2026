extends SceneTree
## Lets the houses fight each other with the rules and numbers of the game: random armies of equal cost on open ground.
## godot --headless --path game -s res://tests/balance.gd -- CREDITS RADAR(0/1) FIGHTS SEED PAIRS...   e.g. 3000 1 40 1 ik tv
## HEROES=both, one (only the first house) or none (the default): heroes come on top of the army.
## HEROES=paid takes their price out of the first house's army instead.
var rng := RandomNumberGenerator.new()

func army(h: String, credits: float, radar: bool) -> Array:
	var pool := []
	var share := []
	var total := 0.0
	for k: String in Catalog.units(h):
		var d := Catalog.info(k, h)
		if d.shot != "" and not d.traits.has("hero") and d.from != "airfield" and not d.shot in ["siege", "charge"] and (radar or not "radar" in d.needs):
			pool.append(k)
			share.append(-log(maxf(rng.randf(), 1e-6)))
			total += share[-1]
	var out := []
	var spent := 0.0
	for i in pool.size():
		var c: float = Catalog.info(pool[i], h).cost
		var n: float = share[i] / total * credits / c
		for j in int(n) + int(rng.randf() < fmod(n, 1.0)):
			out.append(pool[i])
			spent += c
	while spent > credits * 1.03 and out:
		var i := rng.randi() % out.size()
		spent -= Catalog.info(out[i], h).cost
		out.remove_at(i)
	for i in 40:
		var k: String = pool[rng.randi() % pool.size()]
		if spent < credits * 0.97 and spent + Catalog.info(k, h).cost <= credits * 1.03:
			out.append(k)
			spent += Catalog.info(k, h).cost
	return out

func sum(l: Array, h: String) -> float:
	var c := 0.0
	for k in l:
		c += Catalog.info(k, h).cost
	return c

func _initialize() -> void:
	var map: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/maps/twin_plateaus.json"))
	var n := 44
	map.size = n
	map.start = [[2, 2], [38, 38]]
	# open ground only: half the fights on sand, half on rock
	var flat := {}
	for g in ["s", "r"]:
		var m := map.duplicate()
		m.terrain = []
		for y in n:
			m.terrain.append(g.repeat(n))
		m.spires = []
		m.props = []
		m.ember = {}
		flat[g] = m
	var slow := 0
	var a := OS.get_cmdline_user_args()
	rng.seed = int(a[3])
	for i in range(4, a.size()):
		var win := 0.0
		var score := 0.0
		for f in int(a[2]):
			var with := OS.get_environment("HEROES")
			var one := army(a[i][0], float(a[0]) - (1000.0 if with == "paid" else 0.0), a[1] == "1")
			var two := army(a[i][1], float(a[0]), a[1] == "1")
			if with in ["both", "one", "paid"]:
				one.append(Heroes.hero_of(a[i][0]))
			if with == "both":
				two.append(Heroes.hero_of(a[i][1]))
			var w := World.new()
			w.setup(flat["s" if f % 2 else "r"], [a[i][0], a[i][1]], 0.0, f + 1)
			for b in w.buildings.duplicate():
				for c in w.taken.keys():
					w.taken.erase(c)
			for u: Unit in w.units.duplicate():
				w.units.erase(u)
			var flip := f % 4 >= 2
			var mid := Vector2i(n / 2, n / 2)
			for side in 2:
				var list: Array = [one, two][side]
				var x := (-9 if side == 0 else 9) * (-1 if flip else 1)
				for k in list:
					var c := w.free_cell(k, mid + Vector2i(x, x / 9 * -2))
					if c.x >= 0:
						w.add_unit(k, w.sides[side], c)
			for side in 2:
				var g: Array[Unit] = []
				for u in w.units:
					if u.side == w.sides[side]:
						g.append(u)
				w.order_move(g, mid + Vector2i((9 if side == 0 else -9) * (-1 if flip else 1), 0), true)
			var t := 0.0
			while t < 110.0:
				w.step(1.0 / 12.0)
				if int(t * 12.0) % 6 == 0:
					for u in w.units:
						if Heroes.is_hero(u):
							HeroBrain.think(w, u)
				t += 1.0 / 12.0
				if int(t / 6.0) != int((t - 1.0 / 12.0) / 6.0):          # nobody stands around while enemies are left
					for sd in w.sides:
						var foes := w.units.filter(func(u): return u.side != sd)
						var idle: Array[Unit] = []
						for u in w.units:
							if u.side == sd and u.order == Unit.Order.IDLE and u.target == null:
								idle.append(u)
						if foes and idle:
							w.order_move(idle, foes[rng.randi() % foes.size()].cell, true)
				var left := [0, 0]
				for u in w.units:
					left[u.owner.index] += 1
				if left[0] == 0 or left[1] == 0:
					break
			slow += int(t >= 110.0)
			var v := [0.0, 0.0]
			for u in w.units:
				v[u.owner.index] += u.def.cost * u.hp / u.def.hp
			score += v[0] / maxf(1.0, sum(one, a[i][0])) - v[1] / maxf(1.0, sum(two, a[i][1]))
			win += 1.0 if v[0] > v[1] * 1.05 + 1.0 else (0.0 if v[1] > v[0] * 1.05 + 1.0 else 0.5)
		print("%s %s credits: %.1f of %s, value left %+.2f" % [a[i], a[0], win, a[2], score / int(a[2])])
	print("timeouts ", slow)
	quit()
