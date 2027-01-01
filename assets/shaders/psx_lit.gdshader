// PS1-style lit surface: vertex snapping to the internal resolution grid,
// affine texture mapping, nearest filtering, Lambert diffuse, no specular.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
global uniform float psx_wind;
uniform bool sea_rock = false;
varying float rock_height;
uniform float branch_sway = 0.0;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
// 0 for screen-filling geometry (terrain, sea) where affine swim gets too strong.
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 affine_uv;

void vertex() {
	rock_height = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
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
	// Interpolating uv*w and w perspective-correctly, then dividing, yields affine UVs.
	affine_uv = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine * affine_amount);
	vec4 c = texture(albedo_tex, uv) * tint;
	if (sea_rock) {
		float dry = smoothstep(0.1, 0.85, rock_height + c.r * 0.6);
		c.rgb *= mix(vec3(0.32, 0.45, 0.43), vec3(1.0), dry);
	}
	ALBEDO = c.rgb * COLOR.rgb;
	// Vertex alpha is how much of the sky's ambient reaches the surface (1 out
	// in the open; low deep inside a tomb). Direct lights - the sun through a
	// doorway, a lamp - are left alone, so a lamp still glows in the dark.
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
