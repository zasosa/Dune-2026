shader_type canvas_item;
// A light edge around a soldier's picture: only the owner of a disguised unit sees it.
uniform vec4 edge : source_color = vec4(0.59, 1.0, 0.35, 1.0);
uniform float wide = 2.5;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float near = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.7853982;
		near = max(near, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * wide * TEXTURE_PIXEL_SIZE).a);
	}
	COLOR = vec4(mix(edge.rgb, c.rgb, c.a), max(c.a, near * edge.a)) * tint;
}
