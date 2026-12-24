shader_type canvas_item;
// Scene transition: diagonal colour bars sweep across and off.

uniform float progress = 0.0;

void fragment() {
	float along = UV.x * 0.6 + UV.y * 0.4;
	float behind = progress * 1.7 - along;
	vec3 color = vec3(0.0, 0.9, 1.0);
	if (behind < 0.0) {
		color = vec3(0.10, 0.04, 0.24);
	} else if (behind < 0.12) {
		color = vec3(1.0, 0.18, 0.58);
	} else if (behind < 0.24) {
		color = vec3(1.0, 0.9, 0.0);
	}
	COLOR = vec4(color, step(behind, 0.36));
}
