// One opaque surface across town and meadow. The cover uses unsnapped world
// coordinates so the edge of a patch stays put as the camera turns.
shader_type spatial;
render_mode diffuse_lambert, specular_disabled, cull_back;

global uniform vec2 psx_resolution;
global uniform float psx_affine;
uniform sampler2D albedo_tex : source_color, filter_nearest, repeat_enable;
uniform sampler2D grass_tex : source_color, filter_nearest, repeat_enable;
uniform vec2 uv_scale = vec2(0.22);
uniform vec4 tint : source_color = vec4(1.0);
varying vec3 affine_uv;
varying float cover;

void vertex() {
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
	ALBEDO = mix(soil, grass, amount) * tint.rgb * COLOR.rgb;
	AO = COLOR.a;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
