class_name EmberField
extends Node2D
## Spice: orange powder in the sand. One sheet over the visible ground, drawn from the amount left on each tile,
## so a field thins out softly where it is harvested.

const FULL := 82.0                     ## amount at which the powder is thickest
var world: World
var camera: ViewCamera
var amounts: Image
var texture: ImageTexture
var sheet := ColorRect.new()
var _wait := 0.0

const CODE := "shader_type canvas_item;
render_mode blend_mul;                // tints the sand, so dunes and shadows stay visible
uniform sampler2D amounts : filter_linear;
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D grit : repeat_enable, filter_linear;
uniform vec2 origin; uniform vec2 area; uniform float tiles;
float bumps(vec2 q) { return texture(grit, q / 190.0).r * 0.6 + texture(grit, q.yx / 83.0 + 0.3).r * 0.4; }
void fragment() {
	vec2 p = origin + UV * area;
	vec2 q = p * vec2(1.0, 2.0);
	vec2 g = vec2(p.x / 128.0 + p.y / 64.0, p.y / 64.0 - p.x / 128.0);
	float big = texture(noise, q / 1500.0).r;
	float mid = texture(noise, q / 430.0 + 0.4).r;
	float fine = texture(noise, q / 120.0 + 0.7).r;
	vec2 bend = vec2(mid - 0.5, texture(noise, q.yx / 430.0 + 0.1).r - 0.5) * 1.9;
	float left = texture(amounts, (g + bend) / tiles).r;
	if (left < 0.004) { discard; }
	float rough = (fine - 0.5) * 0.55 + (mid - 0.5) * 0.45;
	float cover = smoothstep(0.03, 0.30, left + rough * 0.42);
	float deep = smoothstep(0.08, 0.72, left + (big - 0.5) * 0.9 + rough * 0.35);
	vec3 c = mix(vec3(0.90, 0.44, 0.17), vec3(0.86, 0.29, 0.06), deep);
	c = mix(c, vec3(0.96, 0.50, 0.20), smoothstep(0.56, 0.80, mid) * 0.35);
	float lit = bumps(q) - bumps(q + vec2(5.0, 6.0));
	c *= 1.0 + clamp(lit * 1.5, -0.32, 0.26);
	float dark = smoothstep(0.60, 0.78, texture(noise, q / 62.0).r) * smoothstep(0.42, 0.66, texture(noise, q / 520.0 + 0.55).r);
	c = mix(c, vec3(0.36, 0.13, 0.05), dark * 0.50);
	vec3 tint = min(c / vec3(0.87, 0.69, 0.46), vec3(1.0));
	COLOR = vec4(mix(vec3(1.0), tint, cover * mix(0.80, 1.0, deep)), 1.0);
}"


static func noise(frequency: float, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 11
	n.noise_type = kind
	n.frequency = frequency
	n.fractal_octaves = 4
	return ImageTexture.create_from_image(n.get_seamless_image(256, 256))


func setup(w: World, c: ViewCamera) -> void:
	world = w
	camera = c
	z_index = -90
	amounts = Image.create(w.size, w.size, false, Image.FORMAT_L8)
	for t: Vector2i in w.ember:
		_mark(t)
	texture = ImageTexture.create_from_image(amounts)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	m.set_shader_parameter("amounts", texture)
	m.set_shader_parameter("noise", noise(0.018))
	m.set_shader_parameter("grit", noise(0.05, FastNoiseLite.TYPE_CELLULAR))
	m.set_shader_parameter("tiles", float(w.size))
	sheet.material = m
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)


func _mark(t: Vector2i) -> void:
	var a := clampf(world.ember.get(t, 0.0) / FULL, 0.0, 1.0)
	amounts.set_pixel(t.x, t.y, Color(a, a, a))


func _process(dt: float) -> void:
	_wait -= dt
	if _wait <= 0.0 and not world.ember_changed.is_empty():
		_wait = 0.2
		for t: Vector2i in world.ember_changed:
			_mark(t)
		world.ember_changed.clear()
		texture.update(amounts)
	var a := camera.area()
	sheet.position = a.position
	sheet.size = a.size
	var m: ShaderMaterial = sheet.material
	m.set_shader_parameter("origin", a.position)
	m.set_shader_parameter("area", a.size)
