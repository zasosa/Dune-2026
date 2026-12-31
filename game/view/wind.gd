class_name Wind
extends Node2D
## Weather over the desert. Mostly it is calm; now and then wind comes up for half a minute, with sand that snakes
## over the ground, flying grains, gusts and small whirlwinds.
## Everything thick stays below units and buildings; what drifts above them is thin.

const GRAINS := 70
const CALM := [80.0, 170.0]             ## seconds without wind, from and to
const SPELL := [22.0, 38.0]             ## seconds of wind
static var on := true

var world: World
var camera: ViewCamera
var time := 0.0
var strength := 0.0                    ## 0 calm, 1 a strong gust
var drift := Vector2.ZERO              ## how far the wind has carried the sand, in screen units
var blow := Vector2(1.0, 0.32).normalized()
var sheet := ColorRect.new()
var grains: Array = []
var devils: Array[Devil] = []
var _calm := randf_range(45.0, 90.0)
var _spell := 0.0
var _gust := 0.0
var _next_gust := 0.0

const CODE := "shader_type canvas_item;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D sand : filter_linear;
uniform vec2 origin; uniform vec2 area; uniform vec2 drift; uniform vec2 blow; uniform float strength; uniform float fade; uniform float tiles;
void fragment() {
	vec2 p = origin + UV * area;
	vec2 g = vec2(p.x / 128.0 + p.y / 64.0, p.y / 64.0 - p.x / 128.0) / tiles;
	float open = texture(sand, g).r;
	vec2 q = p * vec2(1.0, 1.7) - drift;
	vec2 along = vec2(dot(q, blow), dot(q, vec2(-blow.y, blow.x)));
	float bend = texture(noise, q / 1900.0).r - 0.5;
	float thin = texture(noise, vec2(along.x / 2100.0, along.y / 260.0 + bend * 0.9)).r;
	float fine = texture(noise, vec2(along.x / 700.0, along.y / 70.0 + bend * 2.0)).r;
	float where = texture(noise, (p - drift * 0.55) / 2600.0 + 0.37).r;
	float veil = smoothstep(0.50, 0.72, thin) * (0.45 + 0.55 * fine) * smoothstep(0.62 - 0.32 * strength, 0.80, where + 0.18 * strength);
	vec2 inside = min(g, 1.0 - g) * tiles;
	veil *= smoothstep(-1.0, 2.5, min(inside.x, inside.y));
	COLOR = vec4(1.0, 0.90, 0.69, veil * mix(0.18, 0.46, open) * (0.40 + 0.60 * strength) * fade);
}"


func setup(w: World, c: ViewCamera) -> void:
	world = w
	camera = c
	z_index = 48
	sheet.z_as_relative = false
	sheet.z_index = -45                  # above the ground and tracks, below rings, shadows' owners and units
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 4
	n.seed = 7
	m.set_shader_parameter("noise", ImageTexture.create_from_image(n.get_seamless_image(256, 256)))
	var mask := Image.create(w.size, w.size, false, Image.FORMAT_L8)
	for y in w.size:
		for x in w.size:
			mask.set_pixel(x, y, Color.WHITE if w.terrain[y][x] == "s" else Color.BLACK)
	m.set_shader_parameter("sand", ImageTexture.create_from_image(mask))
	m.set_shader_parameter("tiles", float(w.size))
	sheet.material = m
	add_child(sheet)
	for i in GRAINS:
		grains.append([Vector2(randf(), randf()), randf_range(0.7, 1.5)])


func _process(dt: float) -> void:
	visible = on
	if not on:
		return
	time += dt
	blow = Vector2.from_angle(0.30 + 0.22 * sin(time * 0.021))
	_spell -= dt
	if _spell <= 0.0:
		_calm -= dt
		if _calm <= 0.0:
			_spell = randf_range(SPELL[0], SPELL[1])
			_calm = randf_range(CALM[0], CALM[1])
			_next_gust = randf_range(5.0, 10.0)
	_next_gust -= dt
	if _next_gust <= 0.0:
		_gust = randf_range(4.0, 8.0)
		_next_gust = _gust + randf_range(8.0, 16.0)
	_gust -= dt
	var goal := 0.0
	if _spell > 0.0:
		goal = 1.0 if _gust > 0.0 else 0.45
	strength = move_toward(strength, goal, dt * (0.28 if goal > strength else 0.12))
	sheet.visible = strength > 0.0
	if strength <= 0.0:
		queue_redraw()
		return
	drift += blow * dt * lerpf(90.0, 330.0, strength)
	var a := camera.area()
	sheet.position = a.position
	sheet.size = a.size
	var m: ShaderMaterial = sheet.material
	m.set_shader_parameter("origin", a.position)
	m.set_shader_parameter("area", a.size)
	m.set_shader_parameter("drift", drift)
	m.set_shader_parameter("blow", blow)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("fade", fade())
	if strength > 0.35 and devils.size() < 2 and randf() < dt * 0.08:
		_whirl(a)
	devils = devils.filter(func(d): return is_instance_valid(d) and not d.is_queued_for_deletion())
	queue_redraw()


## How much of the wind can be seen and heard: nothing in a calm.
func fade() -> float:
	return smoothstep(0.0, 0.35, strength)


func _whirl(a: Rect2) -> void:
	for i in 12:
		var p := Iso.to_grid(a.position + Vector2(randf(), randf()) * a.size)
		var c := Vector2i(p.floor())
		if c.x > 1 and c.y > 1 and c.x < world.size - 2 and c.y < world.size - 2 and world.on_sand(c):
			var d := Devil.new()
			d.wind = self
			d.position = Iso.to_screen(p)
			d.big = randf_range(0.6, 1.0)
			get_parent().actors.add_child(d)
			devils.append(d)
			return


func _draw() -> void:
	if strength <= 0.0:
		return
	var a := camera.area()
	for g in grains:
		var p: Vector2 = g[0] * a.size * 1.2 + drift * 2.2 * g[1] - a.position
		p = a.position + Vector2(fposmod(p.x, a.size.x), fposmod(p.y, a.size.y))
		draw_line(p, p - blow * lerpf(7.0, 30.0, strength) * g[1], Color(1.0, 0.93, 0.76, (0.10 + 0.30 * strength) * fade()), 1.3)


## A small whirlwind that wanders over the sand and falls apart on rock.
class Devil extends Node2D:
	var wind: Wind
	var big := 1.0
	var age := 0.0
	var life := 9.0

	func _process(dt: float) -> void:
		age += dt
		position += (wind.blow * 46.0 + Vector2(sin(age * 1.7), cos(age * 1.3) * 0.5) * 34.0) * dt
		var c := Vector2i(Iso.to_grid(position).floor())
		if age < life - 1.2 and (c.x < 1 or c.y < 1 or c.x >= wind.world.size - 1 or c.y >= wind.world.size - 1 or not wind.world.on_sand(c)):
			life = age + 1.2
		if age > life or not Wind.on:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var a := smoothstep(0.0, 1.2, age) * (1.0 - smoothstep(life - 1.2, life, age))
		for i in 22:
			var h := i / 21.0
			var r := (13.0 + 30.0 * h * h + 9.0 * h) * big
			var turn := age * (8.0 - 3.0 * h) + i * 0.9
			var at := Vector2(sin(age * 2.4 + h * 3.4) * 11.0 * h, -h * 125.0 * big)
			var thin := a * (1.0 - 0.75 * h)
			var puff := Vector2(r * 1.7, r * 0.95)
			draw_texture_rect(WormView.Ridge.blob, Rect2(at - puff / 2 + Vector2(cos(turn) * r * 0.45, sin(turn) * r * 0.2), puff), false, Color(0.99, 0.88, 0.66, 0.26 * thin))
			draw_texture_rect(WormView.Ridge.blob, Rect2(at - puff * 0.4 + Vector2(-cos(turn) * r * 0.6, -sin(turn) * r * 0.25 + 3), puff * 0.8), false, Color(0.58, 0.38, 0.22, 0.13 * thin))
		draw_texture_rect(WormView.Ridge.blob, Rect2(Vector2(-34, -14) * big, Vector2(68, 30) * big), false, Color(0.55, 0.36, 0.2, 0.3 * a))
