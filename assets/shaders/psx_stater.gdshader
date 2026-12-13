shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform sampler2D dies : source_color, filter_nearest, repeat_disable;
varying float rim;
varying vec3 local;

void vertex() {
	rim = 1.0 - step(0.99, abs(NORMAL.z));
	local = VERTEX;
}

void fragment() {
	vec3 gold = vec3(0.85, 0.47, 0.085);
	vec3 base = mix(texture(dies, UV).rgb, gold, rim);
	float key = max(dot(NORMAL, normalize(vec3(-0.45, 0.65, 0.8))), 0.0);
	float stripe = abs(local.x + local.y * 0.35 - NORMAL.x * 1.85 - 0.7);
	float gleam = 1.0 - smoothstep(0.0, 0.34, stripe);
	float light = mix(0.56 + floor(key * 8.0) * 0.085, 0.32 + floor(key * 8.0) * 0.13, rim);
	ALBEDO = base * light + vec3(0.25, 0.17, 0.07) * gleam;
}
