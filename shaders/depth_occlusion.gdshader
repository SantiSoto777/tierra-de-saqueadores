shader_type canvas_item;
// Oclusion por profundidad: dibuja los pixeles de los objetos del mapa
// (palmeras, pozos, estatuas...) encima de un personaje solo cuando sus pies
// estan por encima (detras) de la base del objeto y el pixel cae dentro de su
// silueta. La base de cada pixel va codificada en base_tex (R,G = 16 bits).

uniform sampler2D base_tex : filter_nearest;
// xy = pies del personaje, z = media anchura, w = altura.
uniform vec4 chars[16];
uniform int count = 0;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.5) {
		discard;
	}
	vec4 b = texture(base_tex, UV);
	float base_y = floor(b.r * 255.0 + 0.5) * 256.0 + floor(b.g * 255.0 + 0.5);
	bool show = false;
	for (int i = 0; i < 16; i++) {
		if (i >= count) {
			break;
		}
		vec4 ch = chars[i];
		if (ch.y < base_y - 1.0 && abs(world.x - ch.x) < ch.z && world.y > ch.y - ch.w && world.y < ch.y + 3.0) {
			show = true;
		}
	}
	if (!show) {
		discard;
	}
	COLOR = vec4(c.rgb, 1.0);
}
