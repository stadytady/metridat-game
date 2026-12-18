// psx_lit on a texture atlas: one surface for a whole figure segment instead of
// one per material. Each vertex carries its tile in CUSTOM0 (x, y, size in 0..1;
// w is the material's index, for tests reading the mesh back);
// MeshKit bakes the material's tint into the vertex colour and its uv_scale into
// the UV, so the fragment only wraps UV inside the tile.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float affine_amount : hint_range(0.0, 1.0) = 1.0;

varying vec3 affine_uv;
varying flat vec4 tile;
// x closes the lids, y shifts the gaze by one painted texel.
uniform vec2 expression = vec2(0.0);
varying flat float eye_side;

void vertex() {
	eye_side = UV.x >= 128.0 ? -1.0 : (UV.x >= 64.0 ? 1.0 : 0.0);
	if (eye_side != 0.0) {
		UV.x -= eye_side > 0.0 ? 64.0 : 128.0;
	}
	UV *= uv_scale;
	tile = CUSTOM0;
	vec4 clip = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	vec2 grid = psx_resolution * 0.5;
	clip.xy = round(clip.xy / clip.w * grid) / grid * clip.w;
	POSITION = clip;
	affine_uv = vec3(UV * clip.w, clip.w);
}

void fragment() {
	vec2 uv = mix(UV, affine_uv.xy / affine_uv.z, psx_affine * affine_amount);
	bool lid = false;
	if (eye_side != 0.0 && uv.y >= 8.0/32.0) {
		float x = clamp(uv.x * 32.0, 0.0, 31.999);
		float design = floor(x / 8.0) * 8.0;
		if (expression.x > 0.5) {
			lid = floor(uv.y * 32.0) == 10.0 && abs(x - design - 4.0) < 2.8;
			uv.y = 12.5/32.0;
		} else {
			uv.x = clamp(x - eye_side * expression.y, design + 0.5, design + 7.5) / 32.0;
		}
	}
	// Wrap inside the tile; half a texel in from its edge, so nearest sampling
	// never picks up the neighbour.
	vec2 texel = 0.5 / vec2(textureSize(albedo_tex, 0));
	vec2 a = clamp(tile.xy + fract(uv) * tile.z, tile.xy + texel, tile.xy + tile.z - texel);
	vec4 c = texture(albedo_tex, a) * tint;
	ALBEDO = (lid ? vec3(0.051, 0.020, 0.014) : c.rgb) * COLOR.rgb;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
