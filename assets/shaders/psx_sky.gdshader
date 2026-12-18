shader_type sky;

uniform vec3 weights = vec3(1.0, 0.0, 0.0);
uniform vec3 sun_dir;
uniform vec3 moon_dir;
uniform vec2 weather;
uniform vec3 haze;
uniform bool morning;
uniform vec4 meteor = vec4(0.0);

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

// A staggered grid on the dome keeps the stars small near the poles.
float stars(vec3 ray) {
	vec2 p = ray.xz * (96.0 / (1.0 + ray.y));
	vec2 cell = floor(p);
	float seed = grain(cell);
	vec2 offset = vec2(grain(cell + 17.0), grain(cell - 37.0));
	float d = length(fract(p) - mix(vec2(0.2), vec2(0.8), offset));
	return smoothstep(0.945, 1.0, seed) * (1.0 - smoothstep(0.06, 0.19, d));
}

void sky() {
	float h = max(EYEDIR.y, 0.0);
	float sun = dot(EYEDIR, sun_dir);
	float moon = dot(EYEDIR, moon_dir);
	float warm = smoothstep(0.0, 1.0, sun) * (1.0 - weather.x);
	float night = weights.z;
	float dusk = weights.y;
	vec3 day = morning ? vec3(0.055, 0.26, 0.58) : vec3(0.044, 0.14, 0.26);
	vec3 high = day * weights.x + vec3(0.059, 0.057, 0.146) * dusk + vec3(0.002, 0.004, 0.014) * night;
	vec3 low = (morning ? vec3(0.44, 0.66, 0.86) : vec3(0.52, 0.41, 0.34)) * weights.x
			+ mix(vec3(0.47, 0.25, 0.30), vec3(1.0, 0.24, 0.065), warm) * dusk
			+ vec3(0.022, 0.034, 0.075) * night;
	vec3 c = mix(high, low, exp(-4.3 * h));
	c = mix(c, haze, exp(-16.0 * h));
	c += vec3(1.0, 0.48, 0.16) * warm * (1.0 - night) * smoothstep(0.0, 0.105, h)
		* (0.44 * pow(max(sun, 0.0), 16.0) + 0.46 * pow(max(sun, 0.0), 180.0));
	if (h > 0.0 && sun > 0.99946) {
		c = mix(c, vec3(1.0, 0.94, 0.69), (1.0 - weather.x) * (1.0 - night));
	}
	if (night > 0.0 && h > 0.0) {
		float clear = night * night * smoothstep(0.025, 0.26, h) * (1.0 - weather.x);
		c += vec3(0.58, 0.72, 1.0) * clear * (stars(EYEDIR) + 0.08 * pow(max(moon, 0.0), 72.0));
		if (meteor.w > 0.0 && dot(EYEDIR, meteor.xyz) > 0.94) {
			vec3 delta = EYEDIR - meteor.xyz;
			vec3 heading = vec3(-meteor.z, -0.53, meteor.x);
			vec3 tangent = normalize(heading - meteor.xyz * dot(heading, meteor.xyz));
			float behind = clamp(-dot(delta, tangent), 0.0, 0.18);
			float width = abs(dot(delta, cross(tangent, meteor.xyz)));
			float trail = (1.0 - smoothstep(0.0007, 0.0036, width))
				* (1.0 - smoothstep(0.0, 0.18, behind)) * step(dot(delta, tangent), 0.0);
			float head = 1.0 - smoothstep(0.002, 0.008, length(delta));
			c += vec3(0.83, 0.9, 1.0) * (trail * 0.76 + head) * meteor.w * clear;
		}
		if (moon > 0.9992) {
			c = mix(c, vec3(0.94, 0.90, 0.72), clear);
		}
	}
	float storm = smoothstep(0.0, 0.85, weather.y);
	if (h > 0.015 || storm > 0.0) {
		// One moving cloud bank through every hour, drifting inland at 15 Hz.
		vec2 p = EYEDIR.xz * 2.45 / (h + 0.14);
		p.x += 0.55 + floor(TIME * 15.0) * 0.0012;
		float body = noise_at(p);
		float mass = body * 0.55 + noise_at(p * 2.35) * 0.28 + noise_at(p * 5.6) * 0.12 + noise_at(p * 12.0) * 0.05;
		float edge = mass - 0.545 - 0.035 * night + weather.x * 0.18 + weather.y * 0.09;
		float cover = smoothstep(0.0, 0.11, edge) * smoothstep(0.015, 0.18, h);
		float shade = clamp(0.25 + 1.6 * edge + (noise_at(p + sun_dir.xz * 0.27) - body) * 1.8, 0.0, 1.0);
		shade = floor(shade * 6.0) / 6.0;
		vec3 lit = (morning ? vec3(1.0, 0.97, 0.88) : vec3(0.96, 0.69, 0.48)) * weights.x
				+ vec3(1.0, 0.38, 0.16) * dusk + vec3(0.028, 0.046, 0.095) * night;
		vec3 base = (morning ? vec3(0.45, 0.60, 0.75) : vec3(0.26, 0.26, 0.31)) * weights.x
				+ vec3(0.13, 0.082, 0.14) * dusk + vec3(0.005, 0.009, 0.024) * night;
		vec3 cloud = mix(lit, base, shade);
		cloud = mix(cloud, haze * (1.15 - shade) * (1.0 - 0.38 * weather.y), weather.x);
		// Thin night clouds scatter the moonlight across the disc.
		float backlit = night * night * (1.0 - weather.x) * pow(max(moon, 0.0), 72.0);
		cloud += vec3(0.10, 0.12, 0.16) * backlit * (1.0 - shade);
		cover *= 1.0 - 0.55 * backlit;
		c = mix(c, cloud, cover);
		if (storm > 0.0) {
			// A solid deck behind the ragged lower clouds, merging into rain at the horizon.
			float bank = noise_at(p * 0.63 + vec2(3.1, 7.4));
			float depth = smoothstep(0.23, 0.78, mix(mass, bank, 0.36));
			float light = mix(0.48, 0.035, depth) * (1.0 - 0.48 * shade);
			vec3 ceiling = haze * vec3(0.78, 0.88, 1.0) * light * (1.0 + 1.4 * night);
			c = mix(c, mix(haze, ceiling, 1.0 - exp(-10.0 * h)), storm);
		}
	}
	c = mix(haze, c, smoothstep(0.018, 0.115, h));
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	COLOR = pow(c, vec3(0.4545));
#else
	COLOR = c;
#endif
}
