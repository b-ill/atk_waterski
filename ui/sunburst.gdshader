shader_type canvas_item;
// Title backdrop: spinning rays, a banded sun and a halftone fade into the water.

uniform vec2 pixel_size = vec2(720.0, 640.0);
uniform vec2 centre = vec2(0.5, 0.52);

void fragment() {
	vec2 p = (UV - centre) * pixel_size;
	float r = length(p);
	float ray = step(0.0, sin(atan(p.y, p.x) * 12.0 + TIME * 0.5));
	vec3 sky = mix(vec3(0.36, 0.08, 0.72), vec3(1.0, 0.16, 0.55), UV.y);
	vec3 color = mix(sky, sky * 1.25 + vec3(0.16, 0.06, 0.0), ray);

	float height = p.y / 250.0;
	float slats = step(0.0, height) * step(fract(height * 7.0 - TIME * 0.25), height * 0.75);
	if (r < 250.0 && slats < 0.5) {
		color = mix(vec3(1.0, 0.93, 0.1), vec3(1.0, 0.35, 0.1), clamp(height * 0.5 + 0.5, 0.0, 1.0));
	}

	// Halftone dots shrink away toward the bottom edge.
	vec2 cell = fract(FRAGCOORD.xy / 14.0) - 0.5;
	float cover = 1.0 - smoothstep(0.74, 1.0, UV.y);
	COLOR = vec4(color, step(length(cell), cover * 0.75));
}
