shader_type canvas_item;
// Agua animada para TileMaps: solo toca los pixeles de color agua (no deforma
// el atlas, asi no aparecen costuras entre tiles). Ondas de luz que avanzan,
// destellos y un leve vaiven de color en coordenadas del mundo.

uniform sampler2D noise_a : repeat_enable, filter_linear;
uniform sampler2D noise_b : repeat_enable, filter_linear;
uniform vec2 flow = vec2(0.0, 0.03);
uniform float wave_strength = 0.10;
uniform float glint_strength = 0.45;
uniform vec3 deep_tint = vec3(0.80, 0.93, 1.05);
// true: toda la capa es agua (tiles recortados de ilustraciones).
uniform bool force_water = false;

varying vec2 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float water = force_water ? 1.0 : smoothstep(0.08, 0.22, c.b - max(c.r, c.g * 0.85)) * step(0.35, c.b);
	if (water > 0.0) {
		vec2 p = world_pos;
		float n1 = texture(noise_a, p * 0.0035 + TIME * flow).r;
		float n2 = texture(noise_b, p * 0.0060 - TIME * flow * 1.6 + vec2(0.37, 0.11)).r;
		float wave = (n1 + n2 - 1.0);
		vec3 col = c.rgb * mix(vec3(1.0), deep_tint, 0.5);
		col *= 1.0 + wave * wave_strength * 2.0;
		// Lineas de luz (caustica).
		float caustic = 1.0 - abs(sin((n1 * 6.0 + n2 * 4.0) * 3.1416 + TIME * 0.8));
		col += pow(caustic, 8.0) * 0.12;
		// Destellos.
		float s1 = texture(noise_b, p * 0.021 + TIME * vec2(0.020, 0.035)).r;
		float s2 = texture(noise_a, p * 0.033 - TIME * vec2(0.030, 0.015)).r;
		col += smoothstep(0.40, 0.48, s1 * s2) * glint_strength;
		c.rgb = mix(c.rgb, col, water);
	}
	COLOR = c;
}
