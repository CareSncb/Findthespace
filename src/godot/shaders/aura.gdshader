shader_type spatial;
// Manga battle aura: flame tongues rising around the character. Transparent
// where the surface faces the camera, bright on the silhouette, so a close-up
// still shows the face through it.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 aura_color : source_color = vec4(1.0, 0.81, 0.29, 1.0);
uniform float intensity = 1.0;
uniform float rise_speed = 1.6;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	rim = pow(rim, 1.6);
	vec2 flow = vec2(UV.x * 10.0, UV.y * 3.0 + TIME * rise_speed);
	float flames = noise(flow) * 0.6 + noise(flow * 2.3) * 0.4;
	// Tongues fade towards the top (UV.y = 0 at the top of a CylinderMesh).
	float height_fade = smoothstep(0.0, 0.6, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
	float tongue = smoothstep(0.35, 0.75, flames + (UV.y - 0.5) * 0.6);
	float alpha = clamp(rim * tongue * height_fade * intensity, 0.0, 1.0);
	ALBEDO = mix(aura_color.rgb, vec3(1.0), tongue * 0.35);
	ALPHA = alpha;
}
