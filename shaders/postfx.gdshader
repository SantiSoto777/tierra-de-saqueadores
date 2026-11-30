shader_type canvas_item;
// Post-procesado de pantalla: calima (distorsion por calor), resplandor
// suave, niebla de color, vinyeta y grano de pelicula.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear;

uniform float heat = 0.0;
uniform float bloom = 0.0;
uniform float bloom_threshold = 0.62;
uniform vec4 fog_color = vec4(0.0, 0.0, 0.0, 0.0);
uniform float vignette = 0.35;
uniform vec3 vignette_color = vec3(0.0);
uniform float grain = 0.035;

void fragment() {
	vec2 uv = SCREEN_UV;
	if (heat > 0.0) {
		vec2 n = vec2(texture(noise_tex, uv * vec2(2.0, 4.0) + vec2(0.0, TIME * 0.12)).r,
			texture(noise_tex, uv * vec2(2.0, 4.0) + vec2(0.41, 0.17 + TIME * 0.12)).r) - 0.5;
		uv += n * heat * 0.0035;
	}
	vec3 c = texture(screen_tex, uv).rgb;
	if (bloom > 0.0) {
		vec3 b = textureLod(screen_tex, uv, 3.0).rgb + textureLod(screen_tex, uv, 4.5).rgb;
		c += max(b * 0.5 - bloom_threshold, 0.0) * bloom;
	}
	// Niebla que se acentua hacia los bordes.
	vec2 d = SCREEN_UV - 0.5;
	float edge = clamp(dot(d, d) * 2.4, 0.0, 1.0);
	c = mix(c, fog_color.rgb, fog_color.a * (0.35 + 0.65 * edge));
	c = mix(c, vignette_color, clamp(edge * vignette * 1.6, 0.0, 1.0));
	float g = fract(sin(dot(SCREEN_UV * 1000.0 + fract(TIME * 7.13), vec2(12.9898, 78.233))) * 43758.5453);
	c += (g - 0.5) * grain;
	COLOR = vec4(c, 1.0);
}
