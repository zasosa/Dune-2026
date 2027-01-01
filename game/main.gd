extends Node
## Switches between the menu and a battle.

var current: Node
var sound: Sound


func _ready() -> void:
	DisplayServer.window_set_min_size(Vector2i(1100, 640))
	sound = Sound.new()
	add_child(sound)
	show_menu()
	if "--smoke" in OS.get_cmdline_user_args():
		_smoke()


## Used by the build to check that an installed game really starts a battle.
func _smoke() -> void:
	await get_tree().create_timer(1.0).timeout
	start("t", 1, "normal", Menu.FIRST, true, true)
	await get_tree().create_timer(4.0).timeout
	var game := current as Game
	var fine: bool = game.world.time > 2.0 and game.world.buildings.size() == 2 and game.ground.shown.size() > 0
	print("SMOKE ", "OK" if fine else "FAILED")
	get_tree().quit(0 if fine else 1)


func show_menu() -> void:
	sound.calm()
	Pointer.show("arrow")
	_swap(Menu.new())
	current.chosen.connect(start)
	sound.music("menu")


func start(house: String, opponents: int, level: String, map_name: String, worms := true, fog := false) -> void:
	var enemies := ["k", "t", "i", "v"].filter(func(h): return h != house).slice(0, opponents)
	var game := Game.new()
	game.configure(house, enemies, level, map_name, worms, fog)
	_swap(game)
	game.quit_to_menu.connect(show_menu)
	game.restart.connect(func(): start(house, opponents, level, map_name, worms, fog))
	sound.music("game")


func _swap(to: Node) -> void:
	get_tree().paused = false
	if current:
		current.queue_free()
	current = to
	current.set("sound", sound)
	add_child(current)
