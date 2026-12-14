shader_type spatial;
// Mown grass with painted lines. The pitch is centred on x = 0 and on
// z = centre_z; both halves are drawn the same way (mirrored), goal lines at
// centre_z ± half_length. Line dimensions are in metres times marking_scale
// (world units per metre).
render_mode specular_disabled;

uniform vec4 grass_light : source_color = vec4(0.36, 0.66, 0.27, 1.0);
uniform vec4 grass_dark : source_color = vec4(0.29, 0.56, 0.22, 1.0);
uniform vec4 line_color : source_color = vec4(0.96, 0.97, 0.93, 1.0);
uniform float stripe_width = 5.0;
uniform float line_width = 0.14;
uniform float centre_z = 32.5;
uniform float half_length = 52.5;
uniform float half_width = 34.0;
uniform float marking_scale = 1.0;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float band(float distance_to_line) {
	return 1.0 - smoothstep(line_width * 0.5 - 0.02, line_width * 0.5 + 0.02, abs(distance_to_line));
}

float box_lines(vec2 p, vec2 half_size, float depth, float goal_line_z) {
	// Rectangle open on the goal line: sides |x| = half_size.x for z in [g, g + depth].
	float z0 = goal_line_z;
	float inside_z = step(z0, p.y) * step(p.y, z0 + depth);
	float sides = band(abs(p.x) - half_size.x) * inside_z;
	float front = band(p.y - (z0 + depth)) * step(abs(p.x), half_size.x + line_width);
	return max(sides, front);
}

void fragment() {
	vec2 world_xz = world_position.xz;
	// Fold the far half onto the near one: both halves have the same markings.
	vec2 p = vec2(world_xz.x, centre_z - abs(world_xz.y - centre_z));
	float goal_line_z = centre_z - half_length;
	float m = marking_scale;
	float stripe = mod(floor((world_xz.y - goal_line_z) / (stripe_width * m)), 2.0);
	vec3 grass = mix(grass_light.rgb, grass_dark.rgb, stripe);
	// Gentle noise so the grass is not perfectly flat.
	float grain = fract(sin(dot(floor(p * 6.0), vec2(12.9898, 78.233))) * 43758.5453);
	grass *= 0.96 + grain * 0.06;
	float lines = 0.0;
	lines = max(lines, band(p.y - goal_line_z) * step(abs(p.x), half_width));
	lines = max(lines, band(abs(p.x) - half_width) * step(goal_line_z, p.y) * step(p.y, centre_z + 0.5));
	lines = max(lines, box_lines(p, vec2(20.16 * m, 0.0), 16.5 * m, goal_line_z));
	lines = max(lines, box_lines(p, vec2(9.16 * m, 0.0), 5.5 * m, goal_line_z));
	// Penalty spot and the arc outside the box.
	vec2 spot = vec2(0.0, goal_line_z + 11.0 * m);
	lines = max(lines, 1.0 - smoothstep(0.1 * m, 0.14 * m, length(p - spot)));
	float arc = band(length(p - spot) - 9.15 * m) * step(goal_line_z + 16.5 * m, p.y);
	lines = max(lines, arc);
	// Centre line and circle.
	lines = max(lines, band(p.y - centre_z) * step(abs(p.x), half_width));
	lines = max(lines, band(length(p - vec2(0.0, centre_z)) - 9.15 * m));
	lines = max(lines, 1.0 - smoothstep(0.15 * m, 0.2 * m, length(p - vec2(0.0, centre_z))));
	ALBEDO = mix(grass, line_color.rgb, lines);
	ROUGHNESS = 1.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.0, 0.05, ndl);
	float shadow = mix(0.55, 1.0, smoothstep(0.4, 0.6, ATTENUATION));
	DIFFUSE_LIGHT += LIGHT_COLOR * lit * shadow / PI;
}
