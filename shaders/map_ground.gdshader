shader_type canvas_item;
// Suelo de los mapas ilustrados: nitidez (mascara de enfoque), gradacion de
// color, agua animada (ondas, brillos, cascadas) y sombras de nubes.
// La mascara de agua usa R = agua quieta / rio y G = cascada.

uniform sampler2D water_mask : filter_linear, hint_default_black;
uniform sampler2D noise_a : repeat_enable, filter_linear;
uniform sampler2D noise_b : repeat_enable, filter_linear;

uniform float sharpen = 0.55;
uniform float sharpen_radius = 1.5;
uniform float saturation = 1.08;
uniform float contrast = 1.05;
uniform vec3 tint = vec3(1.0);

uniform float water_distort = 3.0;
uniform vec2 water_flow = vec2(0.0, 0.025);
uniform vec3 water_tint = vec3(0.86, 0.97, 1.08);
uniform float shimmer = 0.32;
uniform float fall_speed = 0.9;

uniform float cloud_strength = 0.0;
uniform float cloud_scale = 0.00045;
uniform vec2 cloud_speed = vec2(0.0045, 0.0022);

vec2 noise2(sampler2D tex, vec2 p) {
	return vec2(texture(tex, p).r, texture(tex, p + vec2(0.37, 0.71)).r) - 0.5;
}

void fragment() {
	vec2 px = TEXTURE_PIXEL_SIZE;
	vec2 wp = UV / px;               // coordenadas en pixeles del mundo
	vec4 m = texture(water_mask, UV);
	float w = m.r;
	float f = m.g;
	float wf = max(w, f);
	vec2 uv = UV;

	if (wf > 0.004) {
		vec2 n1 = noise2(noise_a, wp * 0.004 + TIME * water_flow);
		vec2 n2 = noise2(noise_b, wp * 0.010 - TIME * water_flow * 1.7 + vec2(0.3, 0.1));
		vec2 off = (n1 + n2 * 0.6) * water_distort * w;
		off.y += f * (texture(noise_a, vec2(wp.x * 0.02, wp.y * 0.003 - TIME * fall_speed)).r - 0.5)
			* water_distort * 2.5;
		uv += off * px;
	}

	vec4 c = texture(TEXTURE, uv);

	if (sharpen > 0.0) {
		vec2 r = px * sharpen_radius;
		vec3 blur = (texture(TEXTURE, uv + vec2(r.x, 0.0)).rgb
			+ texture(TEXTURE, uv - vec2(r.x, 0.0)).rgb
			+ texture(TEXTURE, uv + vec2(0.0, r.y)).rgb
			+ texture(TEXTURE, uv - vec2(0.0, r.y)).rgb) * 0.25;
		c.rgb = clamp(c.rgb + (c.rgb - blur) * sharpen, 0.0, 1.0);
	}

	if (wf > 0.004) {
		c.rgb = mix(c.rgb, c.rgb * water_tint, w * 0.6);
		float s1 = texture(noise_b, wp * 0.021 + TIME * vec2(0.020, 0.035)).r;
		float s2 = texture(noise_a, wp * 0.033 - TIME * vec2(0.030, 0.015)).r;
		float glint = smoothstep(0.40, 0.48, s1 * s2);
		c.rgb += glint * shimmer * w;
		float foam = smoothstep(0.55, 0.85,
			texture(noise_a, vec2(wp.x * 0.05, wp.y * 0.006 - TIME * fall_speed * 1.6)).r);
		c.rgb = mix(c.rgb, vec3(0.92, 0.97, 1.0), foam * f * 0.55);
	}

	float l = dot(c.rgb, vec3(0.299, 0.587, 0.114));
	c.rgb = mix(vec3(l), c.rgb, saturation);
	c.rgb = (c.rgb - 0.5) * contrast + 0.5;
	c.rgb *= tint;

	if (cloud_strength > 0.0) {
		float cl = texture(noise_b, wp * cloud_scale + TIME * cloud_speed).r;
		cl = smoothstep(0.48, 0.72, cl);
		c.rgb *= 1.0 - cl * cloud_strength;
	}
	COLOR = c;
}
