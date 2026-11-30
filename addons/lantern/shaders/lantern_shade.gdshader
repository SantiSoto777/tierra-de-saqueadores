shader_type canvas_item;
// Lantern - darkness layers that follow the player. Drawn by LanternShade on a full-screen ColorRect in its own
// CanvasLayer; every distance is in screen pixels (the script converts radius and positions through the canvas
// transform, so camera zoom is handled). `kind` picks the drawing:
//  0 radius · 1 cone · 2 bands · 3 fog of war · 4 cave · 5 sonar · 6 haze · 7 nightmare · 8 reveal · 9 binoculars
//  10 night vision · 11 stage spotlight
// Copyright (c) 2026 Core Systems Asset Factory. See LICENSE.txt.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform sampler2D fog_tex : filter_nearest;
uniform int kind = 0;
uniform vec2 screen_px = vec2(1280.0, 720.0);
uniform vec2 target_px = vec2(640.0, 360.0);
uniform float radius_px = 120.0;
uniform float softness = 0.35;
uniform vec4 darkness : source_color = vec4(0.0, 0.0, 0.02, 0.97);
uniform vec4 rim : source_color = vec4(1.0, 0.6, 0.25, 0.0);
uniform vec2 facing = vec2(1.0, 0.0);
uniform float cone_degrees = 70.0;
uniform float pixel_size = 4.0;
uniform float t = 0.0;
uniform float pulse = 1.0;
uniform float seed = 0.0;
uniform int hole_count = 0;
uniform vec3 holes[8];
uniform vec2 fog_origin_px = vec2(0.0);
uniform vec2 fog_cell_px = vec2(16.0);
uniform vec2 fog_cells = vec2(1.0);
uniform float memory = 0.5;

float sh_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float sh_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(sh_hash(i), sh_hash(i + vec2(1.0, 0.0)), u.x), mix(sh_hash(i + vec2(0.0, 1.0)), sh_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float sh_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += sh_noise(p) * a;
		p = p * 2.1 + vec2(5.2, 1.3);
		a *= 0.5;
	}
	return v;
}

float circle_vis(vec2 px, vec2 c, float r, float soft) {
	float d = length(px - c);
	return 1.0 - smoothstep(r * (1.0 - soft), r, d);
}

float bayer4(vec2 p) {
	ivec2 i = ivec2(mod(p, 4.0));
	int idx = i.x + i.y * 4;
	float m[16] = {0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0};
	return (m[idx] + 0.5) / 16.0;
}

vec3 screen_at(vec2 uv) {
	return texture(screen_tex, uv).rgb;
}

void fragment() {
	vec2 px = UV * screen_px;
	vec3 s = screen_at(SCREEN_UV);
	float l = dot(s, vec3(0.299, 0.587, 0.114));
	vec2 dv = px - target_px;
	float d = length(dv);
	float r = radius_px * pulse;
	float vis = 0.0;
	vec3 tint = darkness.rgb;
	float dark_a = darkness.a;
	vec3 out_c = s;
	if (kind == 0) {
		// RADIUS: a soft circle of sight with a warm rim where the torchlight dies
		vis = circle_vis(px, target_px, r, softness);
		// the rim WARMS what is still visible at the edge of sight; it never paints a ring over the dark
		float ring = exp(-pow((d - r * (1.0 - softness * 0.6)) / (r * 0.2), 2.0));
		vec3 lit = s * mix(vec3(1.0), rim.rgb * 1.6, ring * rim.a);
		out_c = mix(tint, lit, vis);
		out_c = mix(s, out_c, dark_a + (1.0 - dark_a) * vis);
	} else if (kind == 3) {
		// FOG OF WAR: unexplored is black, remembered is a dim grey map, the present is in colour
		vec2 fc = (px - fog_origin_px) / fog_cell_px;
		float seen = 0.0;
		if (fc.x >= 0.0 && fc.y >= 0.0 && fc.x < fog_cells.x && fc.y < fog_cells.y) {
			seen = texture(fog_tex, (floor(fc) + 0.5) / fog_cells).r;
		}
		vis = circle_vis(px, target_px, r, softness);
		vec3 remembered = (vec3(l) * 2.4 + 0.04) * vec3(0.62, 0.66, 0.82) * memory;
		out_c = mix(mix(tint, remembered, seen), s, vis);
	} else if (kind == 8) {
		// REVEAL: black, except around the player and around every node in the reveal group (lamps, campfires)
		vis = circle_vis(px, target_px, r, softness);
		for (int i = 0; i < 8; i++) {
			if (i < hole_count) {
				vis = max(vis, circle_vis(px, holes[i].xy, holes[i].z, softness) * 0.9);
			}
		}
		out_c = mix(tint, s, vis);
	}
	COLOR = vec4(max(out_c, vec3(0.0)), 1.0);
}
