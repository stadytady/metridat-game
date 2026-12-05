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

void vertex() {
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
	// Wrap inside the tile; half a texel in from its edge, so nearest sampling
	// never picks up the neighbour.
	vec2 texel = 0.5 / vec2(textureSize(albedo_tex, 0));
	vec2 a = clamp(tile.xy + fract(uv) * tile.z, tile.xy + texel, tile.xy + tile.z - texel);
	vec4 c = texture(albedo_tex, a) * tint;
	ALBEDO = c.rgb * COLOR.rgb;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
