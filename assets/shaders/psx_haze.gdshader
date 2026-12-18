// Far silhouettes (opposite shore): unlit, drawn past the fog end, blended
// towards the haze color by hand so they read as distant land in the mist.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

global uniform vec2 psx_resolution;

uniform vec4 land_color : source_color = vec4(0.45, 0.42, 0.36, 1.0);
global uniform vec3 psx_haze_linear;
global uniform vec3 psx_light_tint;
global uniform float psx_visibility;
uniform float haze : hint_range(0.0, 1.0) = 0.65;

varying float height;

void vertex() {
	height = VERTEX.y;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
}

void fragment() {
	// Bury the base in the same haze as the foreground, even on high ground.
	float bank = smoothstep(7.0, 49.0, height);
	float clear = smoothstep(110.0, 530.0, psx_visibility);
	float contrast = (1.0 - haze) * bank * clear * 0.69;
	vec3 air = psx_haze_linear;
	if (OUTPUT_IS_SRGB) {
		air = pow(air, vec3(0.4545));
	}
	ALBEDO = mix(air, land_color.rgb * psx_light_tint, contrast);
}
