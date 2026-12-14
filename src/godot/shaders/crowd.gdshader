shader_type spatial;
// Stand full of supporters, painted as rows of coloured dots that bob in time.
render_mode unshaded;

uniform vec4 seat_color : source_color = vec4(0.16, 0.18, 0.26, 1.0);
uniform vec4 home_color : source_color = vec4(0.84, 0.32, 0.21, 1.0);
uniform vec4 away_color : source_color = vec4(0.18, 0.39, 0.71, 1.0);
uniform vec2 rows = vec2(160.0, 18.0);
uniform float excitement = 0.3;
// 0 = full colour; 1 = the stand fades into the dark seats (used behind the
// match HUD so the instructions stay readable).
uniform float dim : hint_range(0.0, 1.0) = 0.0;

float random(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	vec2 cell = floor(UV * rows);
	vec2 local = fract(UV * rows) - 0.5;
	float r = random(cell);
	float bob = sin(TIME * (3.0 + r * 4.0) + r * 20.0) * 0.12 * excitement;
	local.y += bob;
	float head = 1.0 - smoothstep(0.18, 0.24, length(local - vec2(0.0, 0.18)));
	float body = (1.0 - smoothstep(0.3, 0.36, length(vec2(local.x * 1.2, (local.y + 0.28) * 1.3)))) * step(local.y, 0.02);
	vec3 shirt = r < 0.55 ? home_color.rgb : (r < 0.8 ? away_color.rgb : vec3(0.92, 0.92, 0.88));
	vec3 skin = mix(vec3(0.95, 0.78, 0.62), vec3(0.45, 0.29, 0.2), random(cell + 7.0));
	vec3 color = seat_color.rgb;
	color = mix(color, shirt * 0.9, body * step(0.12, r));
	color = mix(color, skin, head * step(0.12, r));
	color = mix(color, seat_color.rgb * 0.7, dim);
	ALBEDO = color * (0.75 + 0.25 * UV.y);
}
