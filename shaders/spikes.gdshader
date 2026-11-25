shader_type spatial;
// Spikes: grey steel with a white shine streak slanting up each face, like the art design.
// Each triangle carries UVs: its two base corners at (0, 0) and (1, 0), the tip at (0.5, 1).
render_mode cull_disabled;

uniform vec4 steel : source_color = vec4(0.56, 0.58, 0.62, 1.0);

void fragment() {
	vec2 uv = UV;
	vec3 c = steel.rgb * (0.75 + 0.35 * uv.y);  // Lighter toward the tip.
	// A short slanted streak, part way up the face.
	float along = uv.y;
	float streak_x = 0.3 + along * 0.12;
	if (along > 0.18 && along < 0.62 && abs(uv.x - streak_x) < 0.035) {
		c = vec3(0.97);
	}
	// A darker line along the base, so a row of spikes reads as separate points.
	if (along < 0.05) {
		c *= 0.55;
	}
	ALBEDO = c;
	METALLIC = 0.7;
	ROUGHNESS = 0.3;
}
