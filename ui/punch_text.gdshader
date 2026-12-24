shader_type canvas_item;
// Fills PunchText's letters with a chrome-style gradient. The script draws
// outlines in ordinary colours and the fill in pure white; only the white
// is replaced.

uniform vec3 top : source_color = vec3(1.0);
uniform vec3 above : source_color = vec3(1.0, 0.9, 0.0);
uniform vec3 below : source_color = vec3(1.0, 0.2, 0.5);
uniform vec3 bottom : source_color = vec3(1.0, 0.7, 0.0);
uniform float cap_height = 40.0;
uniform float shine = 0.0;

varying float is_fill;
varying vec2 local;

void vertex() {
	is_fill = step(2.995, COLOR.r + COLOR.g + COLOR.b);
	local = VERTEX;
}

void fragment() {
	if (is_fill > 0.5) {
		float t = clamp(local.y / cap_height + 0.5, 0.0, 1.0);
		// Two ramps meeting at a hard horizon.
		vec3 fill = t < 0.52 ? mix(top, above, t / 0.52) : mix(below, bottom, (t - 0.52) / 0.48);
		float sweep = fract((local.x + local.y * 0.6) / 900.0 - TIME * 0.45);
		fill = mix(fill, vec3(1.0), shine * smoothstep(0.06, 0.0, abs(sweep - 0.5)));
		COLOR.rgb = fill;
	}
}
