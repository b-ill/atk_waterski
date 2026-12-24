shader_type canvas_item;
// Calm water, fixed to the world: a flat colour with a faint swell and a few
// short ripples, just enough to read the boat's speed against.

// World position of the screen's top-left corner, and the screen's size, in
// metres. origin.y is wrapped by game.gd to one PERIOD, so precision holds up
// on phones however far the boat has gone.
uniform vec2 origin = vec2(0.0);
uniform vec2 view_size = vec2(32.0, 56.0);
uniform float shore_x = 34.0;

uniform vec3 water : source_color = vec3(0.0, 0.35, 0.78);
uniform vec3 far_water : source_color = vec3(0.16, 0.27, 0.74);
uniform float swell : hint_range(0.0, 0.3) = 0.035;
uniform float ripple : hint_range(0.0, 1.0) = 0.13;
uniform vec3 sand : source_color = vec3(0.93, 0.78, 0.45);
uniform vec3 grass : source_color = vec3(0.12, 0.6, 0.38);

const float PERIOD = 40.0;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 p = origin + UV * view_size;
	const float K = TAU / PERIOD;  // Whole multiples along y repeat each PERIOD.
	vec3 color = mix(far_water, water, smoothstep(0.0, 0.5, UV.y));
	color *= 1.0 + swell * sin(p.y * K * 2.0 + 0.8 * sin(p.x * 0.18 + TIME * 0.3));

	// At most one short ripple in each 8 x 5 m cell.
	vec2 cell = floor(p / vec2(8.0, 5.0));
	vec2 inside = p - cell * vec2(8.0, 5.0);
	cell.y = mod(cell.y, PERIOD / 5.0);
	float seed = hash(cell);
	vec2 middle = vec2(2.0 + 4.0 * hash(cell + 7.0), 1.0 + 3.0 * hash(cell + 13.0));
	float width = 0.6 + 0.8 * seed;
	float line = smoothstep(0.09, 0.04, abs(inside.y - middle.y - 0.08 * sin(inside.x * 3.0)));
	line *= smoothstep(width, width * 0.6, abs(inside.x - middle.x)) * step(0.35, seed);
	color = mix(color, vec3(1.0), ripple * line);

	// Banks, only in view on wide screens.
	float bank = abs(p.x) - shore_x - 0.8 * sin(p.y * K * 2.0) - 0.4 * sin(p.y * K * 5.0 + 1.0);
	color = mix(color, vec3(0.75, 0.9, 1.0), step(-0.7 - 0.3 * sin(TIME * 2.0), bank));
	color = mix(color, sand, step(0.0, bank));
	color = mix(color, grass, step(4.0, bank));
	COLOR = vec4(color, 1.0);
}
