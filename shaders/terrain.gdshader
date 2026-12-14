shader_type canvas_item;
// Terrain procédural : herbe texturée, sable, eau animée, sol forestier.
// TEXTURE : R = eau, G = sable (rivage), B = sol de forêt (filtrage linéaire).

uniform float n_tiles = 96.0;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			   mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 t = UV * n_tiles;
	vec4 d = texture(TEXTURE, UV);
	float n = fbm(t * 0.9);

	// Herbe
	float big = fbm(t * 0.11);
	vec3 g1 = vec3(0.40, 0.56, 0.21);
	vec3 g2 = vec3(0.30, 0.47, 0.17);
	vec3 g3 = vec3(0.55, 0.58, 0.27);
	vec3 grass = mix(g1, g2, smoothstep(0.35, 0.65, big));
	grass = mix(grass, g3, smoothstep(0.58, 0.78, fbm(t * 0.06 + 10.0)) * 0.6);
	float fine = vnoise(t * 10.0);
	float blades = vnoise(vec2(t.x * 26.0, t.y * 26.0) + vec2(fine * 3.0));
	grass *= 0.86 + 0.18 * fine + 0.08 * blades;
	float speck = step(0.965, hash(floor(t * 7.0)));
	grass = mix(grass, vec3(0.92, 0.88, 0.55), speck * 0.35);

	// Sol forestier / terre
	vec3 dirt = vec3(0.33, 0.29, 0.17) * (0.85 + 0.3 * fine);
	float forest = smoothstep(0.35, 0.85, d.b + (n - 0.5) * 0.5);
	grass = mix(grass, mix(dirt, g2 * 0.75, 0.4), forest * 0.75);

	// Sable
	float sand_amt = max(d.g, d.r);
	float sand = smoothstep(0.28, 0.5, sand_amt + (n - 0.5) * 0.45);
	vec3 sandc = vec3(0.80, 0.72, 0.50) * (0.9 + 0.14 * vnoise(t * 8.0));
	vec3 col = mix(grass, sandc, sand);

	// Eau
	float wv = d.r + (n - 0.5) * 0.35;
	float water = smoothstep(0.45, 0.53, wv);
	float depth = smoothstep(0.55, 0.98, d.r + (n - 0.5) * 0.15);
	vec3 shallow = vec3(0.22, 0.55, 0.62);
	vec3 deep = vec3(0.09, 0.28, 0.46);
	vec3 wc = mix(shallow, deep, depth);
	float w1 = vnoise(t * 2.2 + vec2(TIME * 0.35, TIME * 0.18));
	float w2 = vnoise(t * 3.4 - vec2(TIME * 0.22, -TIME * 0.1));
	wc += vec3(0.22) * smoothstep(0.62, 0.75, w1 * w2 * 1.6);
	float foam = smoothstep(0.43, 0.48, wv) * (1.0 - smoothstep(0.48, 0.56, wv));
	col = mix(col, wc, water);
	col = mix(col, vec3(0.88, 0.94, 0.95), foam * (0.45 + 0.25 * sin(TIME * 1.5 + t.x + t.y)));

	// Bordure de carte
	vec2 e = min(t, vec2(n_tiles) - t);
	float edge = smoothstep(0.0, 1.5, min(e.x, e.y));
	col *= mix(0.4, 1.0, edge);

	COLOR = vec4(col, 1.0);
}
