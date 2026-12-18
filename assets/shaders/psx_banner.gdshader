// PS1-style hanging cloth: the lit PS1 surface, tied along its top edge and free
// below, so the wind takes the hem out and a ripple runs along it. It moves along
// the cloth's own local z, not its normal: the cloth is two faces back to back,
// and pushing each along its own normal would pull them apart. The offset is
// never negative, so the cloth never swings back into whatever it hangs from.
// UV: x 0..1 along the top edge, y 0 at the tied edge to 1 at the hem.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
global uniform float psx_wind;
uniform bool canopy = false;

uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;
// How far the hem blows out, in metres, how big the ripple along it, how fast.
uniform float swell : hint_range(0.0, 0.8) = 0.32;
uniform float ripple : hint_range(0.0, 0.2) = 0.04;
uniform float speed : hint_range(0.0, 4.0) = 1.3;

varying vec3 affine_uv;

// Keep in step with Agora.banner_offset(): the test checks that one.
float offset(vec2 uv, float t) {
	float hang = pow(clamp(uv.y, 0.0, 1.0), 1.3);
	float gust = 0.6 + 0.4 * sin(t * speed + uv.x * 2.5);
	return hang * (swell * gust + ripple * sin(uv.x * 8.0 + t * speed * 2.1));
}

void vertex() {
	vec2 cloth = UV;
	UV *= uv_scale;
	// Each length of cloth catches the gust a little later along the row.
	float phase = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
	vec3 v = VERTEX + vec3(0.0, 0.0, offset(cloth, TIME + phase));
	if (canopy) {
		float t = floor(TIME * 15.0) / 15.0;
		float wave = sin(t * 2.4 - cloth.x * 6.0 + cloth.y * 1.8);
		float flutter = sin(t * 4.1 + cloth.x * 14.0);
		float wind = clamp(psx_wind, 1.0, 3.0);
		float free_edge = max(-cloth.y, cloth.y - 1.0);
		v = VERTEX;
		if (free_edge > 0.0) {
			float flap = free_edge * wind * (0.12 + 0.09 * wave + 0.045 * flutter);
			v.z += sign(cloth.y) * flap;
			v.y += flap * 0.55;
		} else {
			float loose = 4.0 * cloth.y * (1.0 - cloth.y);
			v.y += loose * wind * (0.038 * wave + 0.012 * flutter);
		}
	}
	VERTEX = v;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(v, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
	affine_uv = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine * affine_amount);
	vec4 c = texture(albedo_tex, uv) * tint;
	// A woven stepped border follows the cloth on both faces.
	vec2 p = abs(uv - 0.5) * vec2(2.4, 1.0);
	float hem = min(1.2 - p.x, 0.5 - p.y);
	float key = abs(fract(uv.x * 10.0) - 0.5);
	float band = abs(uv.y - 0.83 - (key > 0.25 ? 0.045 : -0.045));
	bool turn = abs(key - 0.25) < 0.065 && abs(uv.y - 0.83) < 0.06;
	if (canopy) {
		float panel = fract(uv.x * 7.0);
		if (uv.y < 1.16 && mod(floor(uv.x * 7.0), 2.0) > 0.5) {
			c.rgb = vec3(0.87, 0.72, 0.48);
		}
		if (abs(uv.y - 1.34) < 0.013 || abs(uv.y - 1.2) < 0.009) {
			c.rgb = vec3(0.94, 0.59, 0.19);
		}
		c.rgb *= 0.82 + 0.18 * sin(panel * 3.14159);
	} else if (abs(hem - 0.045) < 0.016 || ((band < 0.017 || turn) && p.x < 1.12)) {
		c.rgb = vec3(0.94, 0.59, 0.19);
	}
	c.rgb *= 0.91 + 0.09 * cos(uv.x * 37.7 + uv.y * 1.5);
	ALBEDO = c.rgb * COLOR.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
