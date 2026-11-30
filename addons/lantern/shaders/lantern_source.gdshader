shader_type canvas_item;
// Lantern - the visible, emissive part of a light source: flames, glow discs, neon tubes, lit glass.
// Every quad is drawn by LanternSource with a vertex colour whose ALPHA selects the drawing (0.1 flame, 0.3 disc,
// 0.5 tube, 0.7 solid) and whose RGB is the tint (or, for a flame, its size in texels / 64 so it stays pixel-crisp).
// `comp` is 1 / the canvas ambient, so a flame reads at its own colour under any CanvasModulate night.
// Copyright (c) 2026 Core Systems Asset Factory. See LICENSE.txt.
render_mode unshaded, blend_add;

uniform vec4 comp = vec4(1.0);
uniform float level = 1.0;
uniform float t = 0.0;
uniform float seed = 0.0;
uniform vec4 flame_core : source_color = vec4(1.0, 0.96, 0.72, 1.0);
uniform vec4 flame_mid : source_color = vec4(1.0, 0.62, 0.16, 1.0);
uniform vec4 flame_edge : source_color = vec4(0.78, 0.16, 0.04, 1.0);

varying vec4 v_col;

void vertex() {
	v_col = COLOR;
}

float lt_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float lt_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = lt_hash(i);
	float b = lt_hash(i + vec2(1.0, 0.0));
	float c = lt_hash(i + vec2(0.0, 1.0));
	float d = lt_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float mode = v_col.a;
	vec3 col = vec3(0.0);
	float a = 0.0;
	if (mode < 0.2) {
		// FLAME: a teardrop that licks upward; snapped to its own texel grid so it matches pixel art
		vec2 res = max(v_col.rg * 64.0, vec2(2.0));
		vec2 uv = (floor(UV * res) + 0.5) / res;
		float y = 1.0 - uv.y;
		float x = (uv.x - 0.5) * 2.0;
		float n1 = lt_noise(vec2(x * 1.7 + seed, y * 2.6 - t * 4.6));
		float n2 = lt_noise(vec2(x * 3.9 - seed * 1.3, y * 5.2 - t * 8.3));
		x += ((n1 - 0.5) * 0.55 + (n2 - 0.5) * 0.22) * y;
		float w = y < 0.26 ? sqrt(max(y, 0.0) / 0.26) * 0.86 : 0.86 * pow(max(1.0 - y, 0.0) / 0.74, 0.75);
		float d = abs(x) / max(w, 0.001);
		float hgt = 0.82 + 0.18 * lt_noise(vec2(t * 5.0, seed * 3.1));
		float body = (1.0 - smoothstep(0.72, 1.0, d)) * (1.0 - smoothstep(hgt * 0.78, hgt, y + (n1 - 0.5) * 0.2));
		float heat = clamp((1.0 - d) * (1.05 - y * 0.95), 0.0, 1.0);
		col = mix(flame_edge.rgb, flame_mid.rgb, smoothstep(0.08, 0.42, heat));
		col = mix(col, flame_core.rgb, smoothstep(0.42, 0.78, heat));
		a = body;
	} else if (mode < 0.4) {
		// DISC: a glowing point (lamp glass, orb, ember, firefly)
		float d = length(UV - 0.5) * 2.0;
		float core = 1.0 - smoothstep(0.08, 0.3, d);
		float halo = exp(-d * d * 5.5) * 0.75 * (1.0 - smoothstep(0.85, 1.0, d));
		col = mix(v_col.rgb, vec3(1.0), core * 0.65);
		a = clamp(core + halo, 0.0, 1.0);
	} else if (mode < 0.6) {
		// TUBE: a neon or fluorescent tube segment; V runs across the tube
		float v = abs(UV.y - 0.5) * 2.0;
		float core = 1.0 - smoothstep(0.1, 0.22, v);
		float halo = exp(-v * v * 7.0) * 0.7;
		col = mix(v_col.rgb, vec3(1.0), core * 0.55);
		a = clamp(core + halo, 0.0, 1.0);
	} else {
		// SOLID: flat emissive glass
		col = v_col.rgb;
		a = 1.0;
	}
	COLOR = vec4(col * comp.rgb * level, a);
}
