// Average a periodic seam over a screen pixel. Take derivatives before
// wrapping the phase, then converge to mean coverage beyond Nyquist.
float filtered_joint(float phase, float radius) {
	float footprint = max(fwidth(phase), 0.008);
	float x = abs(fract(phase + 0.5) - 0.5);
	float half_px = footprint * 0.5;
	float length_in_pixel = max(0.0, min(x + half_px, radius) - max(x - half_px, -radius));
	return mix(length_in_pixel / footprint, radius * 2.0, smoothstep(0.32, 0.85, footprint));
}
