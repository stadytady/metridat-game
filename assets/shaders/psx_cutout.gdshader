// psx_lit with a 1-bit alpha cut-out, both faces drawn: nets, thin cloth.
// Alpha-tested, not blended, so it stays in the opaque pass (no sorting,
// same look in Forward+ and Compatibility).
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_disabled;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
global uniform float psx_wind;
uniform float branch_sway = 0.0;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 affine_uv;

void vertex() {
	if (branch_sway > 0.0) {
		vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float t = floor(TIME * 15.0) / 15.0;
		float gust = sin(t * 1.7 + p.x * 0.59 + p.z * 0.31);
		float tip = sin(p.y * 1.8 + p.z + t * 2.8);
		vec3 offset = vec3(-0.45 - gust * 0.65, 0.13 * tip, 0.35 * tip);
		VERTEX += transpose(mat3(MODEL_MATRIX)) * offset * branch_sway * psx_wind;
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
	ALBEDO = c.rgb * COLOR.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
