// Long waves lose energy on the beach. Keep in sync with Sea.runup().
float runup(float z, float t, float swell) {
	float phase = 1.32 * t + 0.37 * z + 0.64 * sin(z * 0.81 - t * 0.38);
	return swell * (0.105 + 0.155 * sin(phase) + 0.046 * sin(phase * 2.0 + z));
}
