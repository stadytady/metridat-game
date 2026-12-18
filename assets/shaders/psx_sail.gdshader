// PS1-style sail: the lit PS1 surface, with the canvas bellying out of its plane so
// the ship is not carrying a painted board. Pinned at the edges, widest in the
// middle, breathing slowly.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;
// Furled (1) the canvas is gathered up under the yard in a tight roll; set
// per ship (an anchored or moored ship has no use for her sail). Model space:
// the yard of Props.ship runs along z at this height and x.
// (a plain uniform on each ship's own copy, Mats.set_param: the web build
// reads instance uniforms as 0)
uniform float furl : hint_range(0.0, 1.0) = 0.0;
// District.Sail, fixed for each hull throughout the voyage.
uniform int pattern = 0;
uniform float yard_y = 10.15;
uniform float yard_x = 0.82;
// How far the canvas bellies out of the plane, in metres, and how fast it breathes.
uniform float swell : hint_range(0.0, 0.6) = 0.16;
uniform float speed : hint_range(0.0, 4.0) = 1.1;

varying vec3 affine_uv;

void vertex() {
	// strongest in the middle of the canvas, nothing at the bolt ropes
	float belly = sin(clamp(UV.x, 0.0, 1.0) * 3.14159) * sin(clamp(UV.y, 0.0, 1.0) * 3.14159);
	float breath = 0.65 + 0.35 * sin(TIME * speed + UV.x * 5.0);
	// Both faces move together. The foot gathers in loops between the ties.
	vec3 v = VERTEX;
	v.x += belly * swell * breath;
	float loop = 0.5 - 0.5 * cos(UV.x * 25.13274);
	v.y = mix(v.y, yard_y - UV.y * (0.25 + 0.32 * loop), furl);
	v.x = mix(v.x, yard_x + 0.24 * sin(UV.y * 3.14159), furl);
	v.z = mix(v.z, (UV.x - 0.5) * 8.8, furl);
	VERTEX = v;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
	// Interpolating uv*w and w perspective-correctly, then dividing, yields affine UVs.
	affine_uv = vec3(UV * clip.w, clip.w);
}

vec3 dye(vec2 uv) {
	vec2 p = abs(uv - 0.5) * vec2(1.48, 1.0);
	float edge = min(0.74 - p.x, 0.5 - p.y);
	vec3 linen = vec3(1.0);
	vec3 madder = vec3(0.76, 0.13, 0.065);
	vec3 blue = vec3(0.08, 0.34, 0.63);
	vec3 ochre = vec3(1.0, 0.55, 0.12);
	if (pattern == 1) {
		return p.x > 0.55 || abs(p.y - 0.38) < 0.038 ? blue : linen;
	}
	if (pattern == 2) {
		float r = length(p);
		float ray = cos(12.0 * atan(p.y, max(0.0001, p.x)));
		if (r < 0.135 || (r > 0.16 && r < 0.235 + 0.066 * ray)) {
			return ochre;
		}
		return edge < 0.035 ? ochre : vec3(0.06, 0.26, 0.33);
	}
	if (pattern == 3) {
		return abs(p.x - 0.32) < 0.1 ? madder : ochre;
	}
	if (pattern == 4) {
		return abs(p.x + p.y - 0.32) < 0.065 || edge < 0.05 ? linen : madder;
	}
	if (pattern == 5) {
		return edge < 0.06 ? vec3(0.1, 0.38, 0.23) : linen;
	}
	if (pattern == 6) {
		return abs(uv.y - 0.26 - p.x * 0.56) < 0.09 ? linen : blue;
	}
	return edge < 0.03 || abs(edge - 0.047) < 0.005 ? madder : linen;
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine * affine_amount);
	vec4 c = texture(albedo_tex, uv * vec2(8.8, 5.95) * uv_scale) * tint;
	float seam = fract(uv.x * 8.0);
	c.rgb *= 0.92 + 0.08 * sin(seam * 3.14159) - 0.22 * step(0.96, seam);
	c.rgb *= dye(uv);
	ALBEDO = c.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
