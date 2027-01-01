class_name PowerButton
extends Control
## The hero's power: picture, key and waiting time. It stays on screen as long as the hero lives.

const WIDE := 216.0
const NAMES := {"call_worm": "Call a worm", "leap": "Leap", "shield": "Shield", "disguise": "Disguise"}
const AIMS := {"call_worm": "Choose open sand for the worm", "leap": "Choose an enemy unit to leap on", "disguise": "Choose an enemy soldier to copy"}

var game: Game
var _over := false


func _ready() -> void:
	custom_minimum_size = Vector2(WIDE, 92)
	set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -Hud.WIDTH - WIDE - 20
	offset_right = -Hud.WIDTH - 20
	offset_top = -106
	offset_bottom = -14
	mouse_entered.connect(func(): _over = true)
	mouse_exited.connect(func(): _over = false)


func _process(_dt: float) -> void:
	visible = game.world.heroes.living(game.me) != null
	queue_redraw()


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		game.use_power()
		accept_event()


func _draw() -> void:
	var u := game.world.heroes.living(game.me)
	if u == null:
		return
	var power := game.world.heroes.power_of(u)
	var ready := u.wait <= 0.0 and u.hideout == null and u.guise.is_empty() and u.shield <= 0.0
	var font := Look.theme().default_font
	draw_style_box(PaintedFrame.of(game.me.house, "card_ready" if game.tool == "power" else "card_hover" if _over and ready else "card" if ready else "card_off"), Rect2(Vector2.ZERO, size))
	var t := Art.power_icon(u.owner.house, u.kind)
	var pic := Rect2(9, 9, 84, size.y - 18)
	var k := minf(pic.size.x / t.get_width(), pic.size.y / t.get_height())
	var fit := t.get_size() * k
	var at := pic.get_center() - fit / 2.0
	draw_texture_rect(t, Rect2(at, fit), false)
	if u.wait > 0.0:                            # the picture fills up from below while the power comes back
		var left := clampf(u.wait / u.def.traits.cooldown, 0.0, 1.0)
		draw_rect(Rect2(pic.position, Vector2(pic.size.x, pic.size.y * left)), Color(0.06, 0.04, 0.04, 0.74))
		draw_string(font, Vector2(pic.position.x, pic.get_center().y + 11), str(ceili(u.wait)), HORIZONTAL_ALIGNMENT_CENTER, pic.size.x, 32, Color.WHITE)
	draw_string(font, Vector2(100, 30), NAMES[power], HORIZONTAL_ALIGNMENT_LEFT, size.x - 108, 21, Look.CREAM)
	draw_string(font, Vector2(100, 53), state(u), HORIZONTAL_ALIGNMENT_LEFT, size.x - 108, 17, Look.GOLD if ready else Look.DIM.lightened(0.2))
	draw_string(font, Vector2(100, 76), "Key Q", HORIZONTAL_ALIGNMENT_LEFT, size.x - 108, 17, Look.DIM.lightened(0.1))
	draw_rect(Rect2(9, size.y - 8, (size.x - 18) * clampf(u.hp / u.max_hp(), 0.0, 1.0), 3), Color(0.45, 0.9, 0.35) if u.hp > u.max_hp() * 0.4 else Look.BAD)


static func state(u: Unit) -> String:
	if u.hideout:
		return "Inside, %d s" % ceili(maxf(u.inside, 0.0))
	if not u.guise.is_empty():
		return "In disguise"
	if u.shield > 0.0:
		return "Up for %d s" % ceili(u.shield)
	if not u.plan.is_empty():
		return "On the way"
	return "Ready in %d s" % ceili(u.wait) if u.wait > 0.0 else "Ready"
