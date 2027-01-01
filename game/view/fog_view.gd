class_name FogView
extends Node2D
## The shroud over the map: nearly black where nobody of yours has been, a soft shade over land you know but do not see
## right now. It lies above everything on the map and below bars and marks.

const MARGIN := 14.0                   ## tiles it reaches beyond the edge of the map
const CODE := "shader_type canvas_item;
render_mode unshaded;
uniform sampler2D lit_a : filter_linear, repeat_disable; uniform sampler2D lit_b : filter_linear, repeat_disable;
uniform sampler2D known_a : filter_linear, repeat_disable; uniform sampler2D known_b : filter_linear, repeat_disable;
uniform sampler2D noise : filter_linear, repeat_enable;
uniform float blend; uniform float tiles; uniform float strong = 1.0;
varying vec2 place;
void vertex() { place = VERTEX; }
void fragment() {
	float slow = texture(noise, place / 2300.0 + TIME * 0.0035).r;
	float fine = texture(noise, place / 620.0 - TIME * 0.006).r;
	vec2 g = UV + (vec2(slow, fine) - 0.5) * 1.1 / tiles;
	float lit = 0.0; float known = 0.0; float sum = 0.0;
	for (int y = -2; y <= 2; y++) for (int x = -2; x <= 2; x++) {
		vec2 o = vec2(float(x), float(y)) * 0.55;
		float w = exp(-dot(o, o) * 0.9);
		vec2 q = g + o / tiles;
		lit += w * mix(texture(lit_a, q).r, texture(lit_b, q).r, blend);
		known += w * mix(texture(known_a, q).r, texture(known_b, q).r, blend);
		sum += w;
	}
	float black = 1.0 - smoothstep(0.18, 0.80, known / sum);
	float shade = (1.0 - smoothstep(0.22, 0.85, lit / sum)) * 0.50;
	float cloud = 0.5 * slow + 0.5 * fine;
	vec3 tint = mix(vec3(0.075, 0.050, 0.045), mix(vec3(0.040, 0.026, 0.024), vec3(0.105, 0.072, 0.058), smoothstep(0.35, 0.68, cloud)), black);
	COLOR = vec4(tint, max(black, shade) * strong);
}"

var world: World
var side: Side
var strong := 1.0
var _pairs: Array = []                 ## [before, now] as textures, for lit and known
var _age := 0.0
var _shader := ShaderMaterial.new()


func setup(w: World, s: Side) -> void:
	world = w
	side = s
	z_index = 55
	var n := FastNoiseLite.new()
	n.frequency = 0.012
	n.fractal_octaves = 4
	var cloud := NoiseTexture2D.new()
	cloud.noise = n
	cloud.seamless = true
	cloud.width = 256
	cloud.height = 256
	_shader.shader = Shader.new()
	_shader.shader.code = CODE
	_shader.set_shader_parameter("noise", cloud)
	_shader.set_shader_parameter("tiles", float(w.size))
	material = _shader
	for data: PackedByteArray in [w.sight.lit[s.index], w.sight.known[s.index]]:
		_pairs.append([_texture(data), _texture(data)])
	w.sight.looked.connect(func(who: Side):
		if who == side:
			_take())
	_bind()


func _texture(data: PackedByteArray) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(world.size, world.size, false, Image.FORMAT_R8, data))


func _take() -> void:
	var i := 0
	for data: PackedByteArray in [world.sight.lit[side.index], world.sight.known[side.index]]:
		var old: ImageTexture = _pairs[i][0]
		_pairs[i][0] = _pairs[i][1]
		old.update(Image.create_from_data(world.size, world.size, false, Image.FORMAT_R8, data))
		_pairs[i][1] = old
		i += 1
	_age = 0.0
	_bind()


func _bind() -> void:
	_shader.set_shader_parameter("lit_a", _pairs[0][0])
	_shader.set_shader_parameter("lit_b", _pairs[0][1])
	_shader.set_shader_parameter("known_a", _pairs[1][0])
	_shader.set_shader_parameter("known_b", _pairs[1][1])


func _process(dt: float) -> void:
	_age += dt
	_shader.set_shader_parameter("blend", clampf(_age / Sight.OFTEN, 0.0, 1.0))
	if not world.sight.on:                 # the battle is over and the land lies open
		strong = move_toward(strong, 0.0, dt * 0.7)
		_shader.set_shader_parameter("strong", strong)
		visible = strong > 0.0


func _draw() -> void:
	var n := world.size + MARGIN
	var p := PackedVector2Array()
	var uv := PackedVector2Array()
	for c: Vector2 in [Vector2(-MARGIN, -MARGIN), Vector2(n, -MARGIN), Vector2(n, n), Vector2(-MARGIN, n)]:
		p.append(Iso.to_screen(c))
		uv.append(c / world.size)
	draw_polygon(p, PackedColorArray([Color.WHITE]), uv)
