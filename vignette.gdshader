shader_type canvas_item;

// Edge vignette for the archive cabinet: gently darkens the frame edges and
// keeps the centre with the desk fully visible.

uniform float edge_strength : hint_range(0.0, 1.0) = 0.45;
uniform float inner : hint_range(0.0, 1.5) = 0.72;

void fragment() {
	vec2 rel = UV * 2.0 - 1.0;
	rel.x *= 1.12;
	rel.y *= 0.98;
	float dist = length(rel);
	float shade = smoothstep(inner, 1.3, dist);
	COLOR = vec4(0.02, 0.015, 0.01, shade * edge_strength);
}
