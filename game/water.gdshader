shader_type canvas_item;
// Flat-colour arcade water, fixed to the world so the boat's speed reads.

// World position of the screen's top-left corner, and the screen's size, in
// metres. origin.y is wrapped by game.gd to one PERIOD, so precision holds up
// on phones however far the boat has gone.
uniform vec2 origin = vec2(0.0);
uniform vec2 view_size = vec2(32.0, 56.0);
uniform float shore_x = 34.0;

uniform vec3 deep : source_color = vec3(0.04, 0.22, 0.72);
uniform vec3 mid : source_color = vec3(0.0, 0.42, 0.88);
uniform vec3 light : source_color = vec3(0.05, 0.62, 0.95);
uniform vec3 glint : source_color = vec3(0.55, 0.95, 1.0);
uniform vec3 sand : source_color = vec3(1.0, 0.82, 0.38);
uniform vec3 grass : source_color = vec3(0.1, 0.75, 0.42);

const float PERIOD = 40.0;

void fragment() {
	vec2 p = origin + UV * view_size;
	// Whole multiples of K along y, so the pattern repeats exactly each PERIOD.
	const float K = TAU / PERIOD;
	float a = sin(p.x * 0.9 + 1.4 * sin(p.y * K * 3.0 + TIME * 0.7));
	float b = sin(p.y * K * 9.0 + 1.6 * sin(p.x * 0.55 - TIME * 0.6));
	float c = sin(p.x * 1.3 + p.y * K * 6.0 + TIME * 1.1);
	float wave = a + b + 0.7 * c;

	vec3 color = mix(deep, mid, step(-0.9, wave));
	color = mix(color, light, step(0.95, wave));
	color = mix(color, glint, step(2.3, wave));
	// Hot-pink haze toward the horizon end of the screen.
	color = mix(color, vec3(0.75, 0.25, 0.85), 0.35 * (1.0 - smoothstep(0.0, 0.45, UV.y)));

	// Banks, only in view on wide screens.
	float bank = abs(p.x) - shore_x - 0.8 * sin(p.y * K * 2.0) - 0.4 * sin(p.y * K * 5.0 + 1.0);
	color = mix(color, vec3(1.0), step(-0.7 - 0.3 * sin(TIME * 2.0), bank));
	color = mix(color, sand, step(0.0, bank));
	color = mix(color, grass, step(4.0, bank));
	COLOR = vec4(color, 1.0);
}
