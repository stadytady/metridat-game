// PS1 sea. Unlit (Lambert on a flat sea in low sun reads as mud), but every
// polygon gets a flat facet shade against the sun, so the swell shimmers in
// angular steps. Waves: a few directional sines with deep-water dispersion
// (long waves run faster), shoaling near the shore. Foam: whitecaps on crests
// and surf bands running in to the real waterline (shore_tex, sampled from the
// terrain). Foam edges are ordered-dithered like the rest of the frame.
shader_type spatial;
render_mode unshaded, cull_back;

global uniform vec2 psx_resolution;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float texel_meters = 6.0;
uniform float amplitude = 1.0;
uniform float roughness_at_sea = 0.0;
uniform float rainfall = 0.0;
uniform float speed = 0.75;
// The sea's clock, advanced by sea.gd, so scripts can sample the same waves
// (Sea.height_at) and float ships on them.
uniform float sea_time = 0.0;
// A sheltered patch (the harbour by the pier): centre x, z, radius, how much calmer.
uniform vec4 calm = vec4(0.0, 0.0, 1.0, 0.0);
// R = waterline x for z in shore_z_range (see Topo.waterline_x)
uniform sampler2D shingle_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D shore_tex : filter_linear, repeat_disable;
uniform vec2 shore_z_range = vec2(-512.0, 512.0);
// Direction to the key light (sun, or moon at night) and the light colour of
// the hour: both come from DayCycle via global uniforms.
global uniform vec3 psx_key_dir;
global uniform vec3 psx_light_tint;
global uniform vec4 psx_fog_color : source_color;
uniform vec4 foam_color : source_color = vec4(0.84, 0.86, 0.80, 1.0);
uniform vec4 crest_color : source_color = vec4(0.53, 0.66, 0.65, 1.0);

varying vec3 wpos;
varying float crest;
varying float shore_d;

const float BAYER[16] = float[](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0, 3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);

float shore_x(float z) {
	float u = (z - shore_z_range.x) / (shore_z_range.y - shore_z_range.x);
	return texture(shore_tex, vec2(clamp(u, 0.0, 1.0), 0.5)).r;
}

// Sum of directional waves; returns height, writes the normalised crest (-1..1).
float waves(vec2 p, float t, float shoal, out float c) {
	const vec4 W[4] = vec4[](
		// dir.x, dir.y (the way the crests travel: shoreward, -x), wavelength,
		// amplitude; Sea.WAVES is the same list on the CPU
		vec4(-1.0, -0.25, 42.0, 0.55),
		vec4(-0.75, 0.65, 24.0, 0.28),
		vec4(-0.3, -1.0, 14.0, 0.16),
		vec4(-1.0, 0.1, 8.0, 0.09));
	float h = 0.0;
	float total = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 d = normalize(W[i].xy);
		// shoaling: waves shorten and steepen in shallow water
		float len = W[i].z * mix(1.0, 0.6, shoal);
		float k = 6.2831 / len;
		float w = sqrt(9.8 * k) * speed;
		float a = W[i].w * mix(1.0, 1.7, shoal);
		// sharpen crests a little (PS1-friendly "choppy" profile)
		float s = sin(dot(d, p) * k - w * t + float(i) * 1.7);
		h += a * (s + 0.25 * s * abs(s));
		total += a * 1.25;
	}
	c = h / total;
	return h * amplitude;
}

#include "res://assets/shaders/psx_wash.gdshaderinc"

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	shore_d = w.x - shore_x(w.z);
	float shoal = 1.0 - smoothstep(0.0, 70.0, shore_d);
	float c;
	float h = waves(w.xz, sea_time, shoal, c);
	// A low swash replaces the steep crests at the waterline.
	h *= smoothstep(-1.0, 6.0, shore_d);
	h += runup(w.z, sea_time, amplitude) * (1.0 - smoothstep(0.8, 3.5, abs(shore_d))) * smoothstep(-1.9, -0.75, shore_d);
	h *= 1.0 - calm.w * (1.0 - smoothstep(calm.z * 0.5, calm.z, distance(w.xz, calm.xy)));
	VERTEX.y += h;
	crest = c;
	wpos = w + vec3(0.0, h, 0.0);
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
}

// One expanding ring per cell. Change the impact point on every cycle.
float rain_ring(vec2 p, float t) {
	vec2 cell = floor(p);
	float clock = t + fract(dot(cell, vec2(0.618, 0.373)));
	vec3 h = fract(vec3(cell, floor(clock)) * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yxz + 33.33);
	vec2 center = 0.26 + 0.48 * fract((h.xx + h.yz) * h.zy);
	float age = fract(clock);
	float radius = length(fract(p) - center);
	float ring = 1.0 - smoothstep(0.009, 0.028, abs(radius - age * 0.23));
	return ring * (1.0 - age) * step(fract(h.z), rainfall);
}

void fragment() {
	vec2 uv = wpos.xz / texel_meters * uv_scale;
	vec4 a = texture(albedo_tex, uv + vec2(sea_time * 0.010, sea_time * 0.004));
	vec2 cross_uv = vec2(uv.x + uv.y * 0.32, uv.y - uv.x * 0.32);
	vec4 b = texture(albedo_tex, cross_uv * vec2(0.65, 0.36) + vec2(0.024, -0.01) * sea_time);
	vec3 base = mix(a.rgb, b.rgb, 0.5) * tint.rgb;
	float storm = max(0.0, roughness_at_sea);
	float still = max(0.0, -roughness_at_sea);
	float ripple = clamp((a.g + b.g - 0.10) * 5.0, 0.0, 1.0);

	// flat facet normal from screen derivatives: one shade per polygon
	vec3 n = normalize(cross(dFdy(wpos), dFdx(wpos)));
	n *= sign(n.y);
	float lit = clamp(dot(n, normalize(psx_key_dir)), 0.0, 1.0);
	vec3 col = base * (0.56 + 0.75 * lit + 0.24 * ripple);
	col *= mix(vec3(1.0), vec3(0.55, 0.32, 0.28), storm);
	col *= 1.0 + crest * (0.32 + storm * 0.52);
	vec3 lip = crest_color.rgb * mix(1.0, 0.44, storm);
	col = mix(col, lip, smoothstep(0.28, 0.78, crest) * 0.55);
	// A low view catches the horizon colour between the small morning ripples.
	if (still > 0.0) {
		vec3 eye = normalize(CAMERA_POSITION_WORLD - wpos);
		float grazing = pow(1.0 - clamp(eye.y, 0.0, 1.0), 3.0);
		vec3 quiet = mix(vec3(0.032, 0.105, 0.144), base, 0.32);
		quiet *= 0.92 + 0.15 * ripple + 0.06 * crest;
		quiet = mix(quiet, psx_fog_color.rgb, grazing * (0.50 + 0.20 * ripple));
		col = mix(col, quiet, still);
	}

	// foam: whitecaps on high crests + surf bands running to the waterline
	float broken = crest + (ripple - 0.4) * (0.11 + 0.16 * storm);
	float caps = smoothstep(0.60 - 0.15 * storm, 0.88 - 0.17 * storm, broken) * 0.82;
	float d = shore_d;
	float shelves = 1.0 - smoothstep(0.0, 11.0, d + 1.25 * sin(wpos.z * 0.61) + ripple);
	vec3 lagoon = mix(vec3(0.036, 0.255, 0.246), vec3(0.15, 0.44, 0.35), ripple);
	col = mix(col, lagoon * (0.46 + lit * 0.65), shelves * (0.68 - 0.57 * storm));
	float noise = 0.12;
	if (d < 15.0) {
		noise = texture(albedo_tex, wpos.xz * 0.215 + vec2(sea_time * 0.053, 0.0)).g;
	}
	if (d > 0.0 && d < 7.0 && storm < 0.5) {
		// Project dark reef stones and a shoal into the opaque shallows.
		vec2 bed = wpos.xz + 0.09 * vec2(ripple, crest);
		vec3 pebbles = texture(shingle_tex, bed * 0.105).rgb;
		float reef = texture(shingle_tex, bed.yx * 0.034).r;
		float depth = smoothstep(0.0, 0.55, d) * (1.0 - smoothstep(2.4, 7.0, d));
		col *= 1.0 + depth * (0.50 * (reef - 0.45) + 0.30 * (pebbles.r - 0.45));
		vec2 school = vec2(d - 2.8 - 0.68 * sin(sea_time + wpos.z * 0.78), mod(wpos.z + sea_time * 0.65, 12.0) - 6.0);
		if (abs(school.x) < 1.3 && abs(school.y) < 1.5) {
			vec2 cell = floor(school * vec2(2.4, 1.7));
			vec2 fish = fract(school * vec2(2.4, 1.7)) - 0.5;
			fish.y += 0.23 * sin(dot(cell, vec2(2.3, 1.8)));
			fish.x += 0.19 * cos(dot(cell, vec2(3.21, 1.7))) + 0.08 * sin(sea_time * 7.0 + cell.y + fish.y * 4.0);
			float body = length(fish * vec2(9.0, 4.0));
			if (body < 1.0 || (fish.y > 0.19 && fish.y < 0.31 && abs(fish.x) < fish.y - 0.17)) {
				col *= 1.0 - 0.52 * (1.0 - smoothstep(0.6, 1.32, length(school)));
			}
		}
	}
	float lace = sin(wpos.z * 2.2 + d * 1.3) * 0.14 + (noise - 0.12) * 2.6;
	float bands = sin(d * 1.33 + sea_time * 1.32 + sin(wpos.z * 0.58) * 0.85 + lace);
	float surf = smoothstep(0.86, 1.18, bands + lace * 0.45 + crest * 0.35)
			* (1.0 - smoothstep(2.0, 14.0, d)) * (0.47 + storm * 0.37);
	float edge = (1.0 - smoothstep(-0.15, 0.86 + storm * 0.38, d + wpos.y * 2.8 + lace)) * (0.69 + 0.18 * storm);
	float foam = clamp(max(max(caps, surf), edge), 0.0, 1.0);
	foam = mix(foam, edge * 0.16, still);
	ivec2 p = ivec2(FRAGCOORD.xy);
	float th = (BAYER[(p.y % 4) * 4 + (p.x % 4)] + 0.5) / 16.0;
	if (foam > th) {
		col = foam_color.rgb * mix(0.85, 1.05, lit) * mix(vec3(1.0), vec3(0.31, 0.38, 0.46), storm);
	}
	float near_water = 1.0 - smoothstep(6.0, 17.0, distance(CAMERA_POSITION_WORLD, wpos));
	if (rainfall > 0.02 && near_water > 0.0) {
		float t = floor(sea_time * 15.0) / 15.0;
		float rings = rain_ring(wpos.xz * 1.35, t * 1.9);
		rings += rain_ring(wpos.zx * 1.62 + 0.37, t * 2.3);
		col = mix(col, foam_color.rgb, min(1.0, rings) * near_water * 0.25);
	}
	ALBEDO = col * psx_light_tint;
}
