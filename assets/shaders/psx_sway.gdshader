// PS1-style lit surface that the wind moves: steppe grass, feather grass, and
// the straw sheet over the plain. Gusts roll inland as broad bands (along the
// one town wind, Sea.ONSHORE): a blade leans further in a gust and the straw
// turns its pale side up, so from the hill the field shows light waves running
// across it. Same snapping, affine mapping and ambient-in-vertex-alpha as
// psx_lit; the motion is stepped at 15 frames a second like the figures.
//
// How far a vertex moves is its height on the blade, read from UV.y before
// uv_scale: 1 at the root, 0 at the tip (Props.tuft, Flora._blade). `rooted`
// off (the flat straw sheet) means no motion at all, only the shimmer.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
// How hard the wind blows: 1 on a fair day, more in a shower and a storm (Weather).
global uniform float psx_wind;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;
// How far a tip leans in a full gust (m), how much a gust lightens, and
// whether the surface has roots (blades) or lies flat (the straw sheet).
uniform float sway = 0.3;
uniform float shimmer = 0.15;
uniform bool rooted = true;
// The wind, as Sea.ONSHORE (test_grass_wind compares them).
const vec2 WIND = vec2(-1.0, 0.0);
// Gust bands: how far apart (m) and how fast they run inland (m/s).
const float GUST_SPACING = 26.0;
const float GUST_SPEED = 5.0;

varying vec3 affine_uv;
varying float gust_lift;

// 0..1: how much of a gust is on this spot now. Broad bands, bent and broken
// so they do not march in ruled lines.
float gust(vec2 p, float t) {
	vec2 side = vec2(-WIND.y, WIND.x);
	float bend = 6.0 * sin(dot(p, side) * 0.031 + t * 0.07) + 3.0 * sin(dot(p, side) * 0.083 - t * 0.11);
	float along = dot(p, WIND) - t * GUST_SPEED + bend;
	float band = 0.5 + 0.5 * sin(along * 6.2832 / GUST_SPACING);
	float patch = 0.5 + 0.5 * sin(dot(p, side) * 0.047 + dot(p, WIND) * 0.019 + t * 0.05);
	return smoothstep(0.35, 1.0, band) * mix(0.55, 1.0, patch);
}

void vertex() {
	float t = floor(TIME * 15.0) / 15.0;
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float g = gust(wp.xz, t);
	float w = rooted ? clamp(1.0 - UV.y, 0.0, 1.0) : 1.0;
	gust_lift = g * w;
	if (rooted) {
		// a steady lean, the gust on top, and a small flutter of its own
		float flutter = sin(t * 3.1 + wp.x * 1.7 + wp.z * 2.3) * 0.12;
		float lean = sway * psx_wind * w * (0.25 + 0.75 * g + flutter);
		vec3 d = vec3(WIND.x, 0.0, WIND.y) * lean - vec3(0.0, abs(lean) * 0.35, 0.0);
		VERTEX += (inverse(MODEL_MATRIX) * vec4(d, 0.0)).xyz;
	}
	UV *= uv_scale;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
	affine_uv = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine * affine_amount);
	vec4 c = texture(albedo_tex, uv) * tint;
	ALBEDO = c.rgb * COLOR.rgb * (1.0 + shimmer * gust_lift * min(psx_wind, 2.0));
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
