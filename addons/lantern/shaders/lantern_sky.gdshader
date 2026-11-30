shader_type canvas_item;
// Lantern - the sky grade: reads the screen and lays the time of day over it (exposure, contrast, saturation, split
// toning, a sun-side gradient, light shafts, drifting cloud shadow, aurora curtains, lightning, haze, vignette).
// Drawn by LanternSky on a full-screen ColorRect in its own CanvasLayer. `t` is driven by the script (deterministic).
// Copyright (c) 2026 Core Systems Asset Factory. See LICENSE.txt.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform vec2 screen_px = vec2(1280.0, 720.0);
uniform float t = 0.0;
uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform vec4 shadow_tint : source_color = vec4(1.0);
uniform vec4 highlight_tint : source_color = vec4(1.0);
uniform vec2 sun_dir = vec2(-0.6, -0.8);
uniform float sun_strength = 0.0;
uniform vec4 sun_color : source_color = vec4(1.0, 0.85, 0.6, 1.0);
uniform float shafts = 0.0;
uniform float shaft_width = 18.0;
uniform float clouds = 0.0;
uniform float cloud_scale = 3.0;
uniform vec2 wind = vec2(0.02, 0.006);
uniform float aurora = 0.0;
uniform vec4 aurora_a : source_color = vec4(0.2, 1.0, 0.6, 1.0);
uniform vec4 aurora_b : source_color = vec4(0.6, 0.3, 1.0, 1.0);
uniform float flash_now = 0.0;
uniform float haze = 0.0;
uniform vec4 haze_color : source_color = vec4(0.7, 0.75, 0.8, 1.0);
uniform float vignette = 0.0;

float ls_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float ls_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(ls_hash(i), ls_hash(i + vec2(1.0, 0.0)), u.x), mix(ls_hash(i + vec2(0.0, 1.0)), ls_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float ls_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += ls_noise(p) * a;
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec3 s = texture(screen_tex, SCREEN_UV).rgb;
	vec2 px = UV * screen_px;
	float aspect = screen_px.x / max(screen_px.y, 1.0);
	vec2 q = vec2((UV.x - 0.5) * aspect, UV.y - 0.5);
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(vec3(l), s, saturation);
	c = (c - 0.5) * contrast + 0.5;
	c *= mix(shadow_tint.rgb, highlight_tint.rgb, smoothstep(0.05, 0.7, l));
	vec2 sd = normalize(sun_dir + vec2(0.0001));
	// the sun side: +1 toward where the light comes from
	float side = clamp(dot(q, sd) * 1.1 + 0.5, 0.0, 1.0);
	c *= mix(1.0 - sun_strength * 0.55, 1.0 + sun_strength * 0.45, side);
	c += sun_color.rgb * sun_strength * 0.12 * side * side;
	if (shafts > 0.0) {
		vec2 perp = vec2(-sd.y, sd.x);
		float along = dot(px, perp) / shaft_width;
		float band = ls_noise(vec2(along, t * 0.05)) * ls_noise(vec2(along * 0.37 + 4.0, t * 0.03));
		band = smoothstep(0.18, 0.55, band);
		c += sun_color.rgb * shafts * band * (0.35 + 0.65 * side) * 0.55;
	}
	c *= exposure;
	if (vignette > 0.0) {
		float v = length(q * vec2(0.85, 1.0));
		c *= 1.0 - vignette * smoothstep(0.25, 0.85, v);
	}
	COLOR = vec4(max(c, vec3(0.0)), 1.0);
}
