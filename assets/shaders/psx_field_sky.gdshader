shader_type sky;

uniform vec3 sun_dir;
uniform float evening;

float grain(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1137, 0.1379));
	a += dot(a, a.yzx + 19.19);
	return fract((a.x + a.y) * a.z);
}

float noise_at(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(grain(i), grain(i + vec2(1, 0)), f.x),
			mix(grain(i + vec2(0, 1)), grain(i + vec2(1)), f.x), f.y);
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float dusk = clamp(evening * 1.25, 0.0, 1.0);
	vec3 horizon = mix(vec3(0.60, 0.77, 0.87), vec3(0.96, 0.37, 0.15), dusk);
	vec3 zenith = mix(vec3(0.046, 0.23, 0.56), vec3(0.064, 0.068, 0.18), dusk);
	float band = floor(sqrt(h) * 24.0) / 24.0;
	vec3 c = mix(horizon, zenith, band);
	float sun = dot(EYEDIR, sun_dir);
	c += vec3(0.31, 0.23, 0.10) * floor(smoothstep(0.89, 1.0, sun) * 6.0) / 6.0;
	if (sun > 0.9991) {
		c = vec3(1.0, 0.95, 0.74);
	}
	if (h > 0.025) {
		// Project onto a horizontal layer. The onshore wind blows towards -X.
		vec2 p = EYEDIR.xz / (h + 0.12) * 2.8;
		p.x += floor(TIME * 15.0) * 0.0016;
		float mass = noise_at(p) * 0.58 + noise_at(p * 2.4) * 0.29 + noise_at(p * 5.9) * 0.13;
		if (mass > 0.585) {
			float facing = noise_at(p + sun_dir.xz * 0.29) - noise_at(p);
			float shade = floor(clamp(0.35 + facing * 1.7 + (mass - 0.6), 0.0, 1.0) * 4.0) / 4.0;
			vec3 top = mix(vec3(1.0, 0.97, 0.88), vec3(1.0, 0.56, 0.30), dusk);
			vec3 base = mix(vec3(0.48, 0.62, 0.76), vec3(0.22, 0.13, 0.22), dusk);
			float edge = 0.4 + 0.6 * smoothstep(0.585, 0.63, mass);
			c = mix(c, mix(top, base, shade), edge * smoothstep(0.025, 0.22, h));
		}
	}
	COLOR = c;
}
