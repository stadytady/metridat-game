// Broken silhouettes in a 16-pixel grid. Only covered pixels write depth.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = mat4(vec4(size, 0., 0., 0.), vec4(0., size, 0., 0.),
		vec4(0., 0., size, 0.), VIEW_MATRIX * MODEL_MATRIX[3]);
}

void fragment() {
	vec2 cell = floor(UV * 16.);
	vec2 p = (cell + 0.5) / 8. - 1.;
	float grain = fract(52.982 * fract(dot(cell, vec2(0.06711, 0.00584))));
	float density = 0.64 * (1. - smoothstep(0.07, 0.96, length(p)));
	if (grain >= density) {
		discard;
	}
	ALBEDO = COLOR.rgb;
}
