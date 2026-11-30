shader_type canvas_item;
// Portal arremolinado (vista cenital): brazos de energia que giran hacia el
// centro, nucleo oscuro con estrellas, borde brillante que parpadea y un
// destello (`flash`) para la apertura y al cruzarlo.

uniform vec4 color_a : source_color = vec4(0.55, 0.2, 1.0, 1.0);
uniform vec4 color_b : source_color = vec4(0.2, 0.9, 1.0, 1.0);
uniform float open = 1.0;
uniform float speed = 1.6;
uniform float flash = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	p.y *= 1.55; // ovalado
	float o = max(open, 0.001);
	float r = length(p) / o;
	float a = atan(p.y, p.x);
	float t = TIME * speed;
	// Brazos en espiral que se tragan la luz hacia el centro.
	float arms = sin(a * 4.0 + log(r + 0.05) * 7.0 + t * 3.2) * 0.5 + 0.5;
	float arms2 = sin(a * 7.0 - log(r + 0.05) * 11.0 - t * 2.1) * 0.5 + 0.5;
	float swirl = pow(arms, 2.0) * 0.75 + arms2 * 0.25;
	// Borde con parpadeo.
	float flick = 0.8 + 0.2 * sin(a * 12.0 + t * 6.0) * sin(t * 3.7 + a * 3.0);
	float ring = smoothstep(1.0, 0.9, r) * smoothstep(0.72, 0.93, r) * flick;
	float halo = smoothstep(1.3, 1.0, r) * step(1.0, r) * 0.45;
	float body = smoothstep(1.0, 0.86, r);
	vec3 col = mix(color_a.rgb, color_b.rgb, swirl);
	// Nucleo oscuro con estrellas que giran.
	float core = 1.0 - smoothstep(0.05, 0.55, r);
	vec2 sp = vec2(a * 3.0 + t * 0.6, r * 6.0 - t * 0.8);
	vec2 cell = floor(sp * 4.0);
	float star = step(0.93, hash(cell)) * (1.0 - length(fract(sp * 4.0) - 0.5) * 2.4);
	col = mix(col, vec3(0.04, 0.0, 0.1) + max(star, 0.0) * color_b.rgb * 1.5, core * 0.85);
	col += ring * color_b.rgb * 1.2;
	col += halo * color_a.rgb;
	col = mix(col, vec3(1.0), clamp(flash, 0.0, 1.0) * body);
	float alpha = body * (0.6 + 0.4 * swirl) + ring + halo;
	alpha = max(alpha, flash * body);
	COLOR = vec4(col, clamp(alpha, 0.0, 1.0) * clamp(open, 0.0, 1.0));
}
