// One opaque surface across town and meadow. The cover uses unsnapped world
// coordinates so the edge of a patch stays put as the camera turns.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
#include "res://assets/shaders/psx_wash.gdshaderinc"
uniform sampler2D sand_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D shingle_tex : source_color, filter_nearest, repeat_enable;
uniform float sea_time;
uniform float swell = 1.0;
varying float elevation;
uniform vec2 uv_scale = vec2(0.22);
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 affine_uv;
varying float cover;

void vertex() {
	elevation = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	vec2 p = UV;
	vec2 town = smoothstep(vec2(62.0, 68.0), vec2(78.0, 82.0), abs(p + vec2(12.0, 0.0)));
	float meadow = max(town.x, town.y);
	cover = mix(0.33, 0.78, meadow)
		+ 0.24 * sin(dot(p, vec2(0.37, 0.23)))
		+ 0.18 * sin(dot(p, vec2(-0.19, 0.53)));
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
	affine_uv = vec3(p * clip.w, clip.w);
}

void fragment() {
	vec2 p = mix(UV, affine_uv.xy / affine_uv.z, 0.16 * psx_affine);
	vec3 soil = texture(albedo_tex, p * uv_scale).rgb;
	vec3 grass = texture(grass_tex, p * 0.24).rgb;
	// Use a second scale of the grass tile for uneven, pixel-sized margins.
	float tuft = texture(grass_tex, UV * 0.093).g;
	float density = cover + 0.68 * (tuft - grass.g) + 0.4 * (soil.r - grass.r);
	density += 0.09 * sin(dot(UV, vec2(1.7, -1.2))) * sin(dot(UV, vec2(0.9, 1.65)));
	float amount = floor(smoothstep(0.36, 0.76, density) * 4.0 + 0.5) * 0.25;
	vec3 land = mix(soil, grass, amount);
	if (elevation < 4.4 && UV.x > 40.0) {
		vec3 sand = texture(sand_tex, p * 0.215).rgb;
		vec3 stones = texture(shingle_tex, p * 0.30).rgb;
		float grain = sand.r - 0.70;
		float shore = elevation + grain * 0.34 + 0.084 * sin(UV.y * 1.9 + UV.x);
		float seam = sin(UV.y * 0.69 + UV.x * 0.42) + 0.65 * sin(UV.y * 2.1);
		float bank = abs(shore - 0.68 - 0.16 * seam);
		float gravel = 1.0 - smoothstep(0.06, 0.46, bank + grain * 0.55 + 0.15 * seam);
		gravel = max(gravel, smoothstep(0.41, 0.75, tuft + grain * 0.85) * 0.76);
		sand = mix(sand, stones, floor(gravel * 4.0 + 0.5) * 0.25);
		float wash = max(runup(UV.y, sea_time, swell), runup(UV.y, sea_time - 0.65, swell) * 0.85);
		float wet = 1.0 - smoothstep(0.12 + wash, 0.66 + wash, shore);
		sand *= mix(vec3(1.0), vec3(0.43, 0.48, 0.54), wet);
		float margin = shore + (tuft - 0.26) * 1.2 + 0.25 * seam;
		land = mix(sand, land, smoothstep(2.42, 3.95, margin));
	}
	ALBEDO = land * tint.rgb * COLOR.rgb;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
