class_name EmberField
extends Node2D
## Spice: orange powder in the sand. One sheet over the visible ground, drawn from the amount left on each tile,
## so a field thins out softly where it is harvested.

const FULL := 60.0                     ## amount at which the powder is thickest
var world: World
var camera: ViewCamera
var amounts: Image
var texture: ImageTexture
var sheet := ColorRect.new()
var _wait := 0.0

const CODE := "shader_type canvas_item;
render_mode blend_mul;                // tints the sand, so dunes and shadows stay visible
uniform sampler2D amounts : filter_linear;   // red: spice, green: cliffs
uniform sampler2D noise : repeat_enable, filter_linear;
uniform sampler2D powder : repeat_enable, filter_linear_mipmap;  // colour, and in alpha how early a spot runs dry
uniform vec2 origin; uniform vec2 area; uniform float tiles;
float n(vec2 q) { return texture(noise, q).r - 0.5; }
void fragment() {
	vec2 p = origin + UV * area;
	vec2 q = p * vec2(1.0, 2.0);
	vec2 g = vec2(p.x / 128.0 + p.y / 64.0, p.y / 64.0 - p.x / 128.0);
	vec2 bend = vec2(n(q / 280.0) * 1.3 + n(q / 112.0) * 0.5, n(q.yx / 280.0 + 0.37) * 1.3 + n(q.yx / 112.0 + 0.61) * 0.5);
	float d = texture(amounts, (g + bend) / tiles).r;
	if (d < 0.004) { discard; }
	vec4 t = texture(powder, p / vec2(1024.0, 512.0));
	float haze = smoothstep(-0.02, 0.60, d) * 0.74 + smoothstep(0.45, 0.95, d) * 0.26;
	float cover = smoothstep(-0.26, 0.26, smoothstep(0.04, 0.80, d) * 1.5 - 0.24 - t.a);
	float a = clamp(haze * 0.68 + cover * 0.58 * smoothstep(0.0, 0.30, d), 0.0, 1.0);
	float rock = max(max(texture(amounts, g / tiles).g, texture(amounts, (g + 0.3) / tiles).g), texture(amounts, (g + 0.6) / tiles).g * 0.9);
	a *= 1.0 - smoothstep(0.30, 0.62, rock);     // cliffs rise up the picture
	vec3 c = mix(t.rgb, vec3(1.0, 0.70, 0.42), (1.0 - smoothstep(0.35, 0.85, d)) * 0.45);
	COLOR = vec4(mix(vec3(1.0), c, a), 1.0);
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
	amounts = Image.create(w.size, w.size, false, Image.FORMAT_RG8)
	for y in w.size:
		for x in w.size:
			_mark(Vector2i(x, y))
	texture = ImageTexture.create_from_image(amounts)
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = CODE
	m.set_shader_parameter("amounts", texture)
	m.set_shader_parameter("noise", noise(0.018))
	m.set_shader_parameter("powder", Art.texture("spice/spice_tint"))
	m.set_shader_parameter("tiles", float(w.size))
	sheet.material = m
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sheet)


func _mark(t: Vector2i) -> void:
	var left: float = world.ember.get(t, 0.0)
	var a := 0.30 * minf(left / 8.0, 1.0) + 0.70 * minf(left / FULL, 1.0)
	amounts.set_pixel(t.x, t.y, Color(a, 1.0 if world.terrain[t.y][t.x] == "c" else 0.0, 0.0))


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
