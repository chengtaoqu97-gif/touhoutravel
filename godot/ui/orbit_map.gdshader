shader_type canvas_item;
varying vec2 point;
uniform float radius = 72.;
void vertex() {
	point = VERTEX - vec2(radius);
}
void fragment() {
	// Clip map tiles, floor plan and vector paths together without a SubViewport.
	COLOR.a *= 1. - smoothstep(radius - 1.4, radius, length(point));
}
