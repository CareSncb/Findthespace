// Find the Space — manga menu backdrop (author: Claude for the Godot refonte).
// Purpose: the background of every menu screen: a dark night-stadium blue,
// speed lines radiating from a focus point (the "action" of a manga panel)
// and a halftone dot screen that thickens towards the bottom.
// Target: Mobile renderer, iPhone portrait. Budget: one full-screen pass,
// no texture samples, no loops, no branches (step/smoothstep/mix only).
shader_type canvas_item;

group_uniforms colours;
uniform vec4 top_color : source_color = vec4(0.059, 0.110, 0.204, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.020, 0.039, 0.078, 1.0);
/** Colour of the speed lines and of the halftone dots. */
uniform vec4 accent_color : source_color = vec4(0.282, 0.478, 0.800, 1.0);
group_uniforms speed_lines;
/** Where the lines converge, in UV (0..1) of the backdrop. */
uniform vec2 focus = vec2(0.5, 0.22);
/** Number of angular slices; about a third of them carry a line. */
uniform float line_count = 90.0;
/** Lines start this far from the focus (UV units), leaving the focus calm. */
uniform float calm_radius : hint_range(0.0, 1.0) = 0.28;
uniform float line_strength : hint_range(0.0, 1.0) = 0.22;
/** Slow turn of the lines, in slices per second (0 = still). */
uniform float drift_speed = 0.35;
group_uniforms halftone;
/** Distance between dots, in screen pixels. */
uniform float dot_spacing = 9.0;
uniform float dot_strength : hint_range(0.0, 1.0) = 0.16;


float hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	vec3 color = mix(top_color.rgb, bottom_color.rgb, uv.y);

	// Speed lines: the angle around the focus picks a slice; a random value per
	// slice decides whether it carries a line and how wide it is.
	vec2 to_pixel = (uv - focus) * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float angle = atan(to_pixel.y, to_pixel.x) / TAU + 0.5;
	float slice_position = angle * line_count + TIME * drift_speed;
	float slice = floor(slice_position);
	float within = fract(slice_position);
	float width = 0.15 + 0.35 * hash(slice + 3.7);
	float has_line = step(0.62, hash(slice));
	// Thin wedge: bright at the slice centre, fading to its edges.
	float wedge = 1.0 - smoothstep(0.0, width, abs(within - 0.5) * 2.0);
	float distance_from_focus = length(to_pixel);
	float outside_calm = smoothstep(calm_radius, calm_radius + 0.25, distance_from_focus);
	color = mix(color, accent_color.rgb, has_line * wedge * outside_calm * line_strength);

	// Halftone: a dot grid in screen pixels whose dots grow towards the bottom.
	vec2 cell = fract(FRAGCOORD.xy / dot_spacing) - 0.5;
	float dot_radius = mix(0.05, 0.42, smoothstep(0.35, 1.0, uv.y));
	float dot_mask = 1.0 - smoothstep(dot_radius - 0.06, dot_radius, length(cell));
	color = mix(color, accent_color.rgb, dot_mask * dot_strength);

	COLOR = vec4(color, 1.0);
}
