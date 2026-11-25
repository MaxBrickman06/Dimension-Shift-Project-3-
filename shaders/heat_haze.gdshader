shader_type spatial;
// Camera lock fields: a red see-through zone that makes everything seen through it ripple,
// like the heat shimmer above a fire. It redraws what's behind it from the screen with a
// small, moving sideways wobble that travels up the screen, then tints it red.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 0.28, 0.28, 1.0);
// How much red is mixed in (0 = clear, 1 = solid red).
uniform float tint_amount = 0.13;
// How far things are pushed around, as a fraction of the screen.
uniform float strength = 0.0045;

void fragment() {
	vec2 uv = SCREEN_UV;
	// Two waves at different speeds and sizes, both rising, so the shimmer never looks regular.
	float wave = sin(uv.y * 70.0 - TIME * 6.0 + sin(uv.x * 9.0) * 1.5)
		+ 0.6 * sin(uv.y * 31.0 - TIME * 3.7 + uv.x * 17.0);
	float wave_y = cos(uv.x * 53.0 - TIME * 4.4 + uv.y * 21.0);
	vec2 offset = vec2(wave, wave_y * 0.5) * strength;
	vec3 behind = textureLod(screen_texture, clamp(uv + offset, vec2(0.001), vec2(0.999)), 0.0).rgb;
	// Filter out some green and blue first, so over the blue sky it reads red, not purple.
	ALBEDO = mix(behind * vec3(1.0, 0.74, 0.7), tint.rgb, tint_amount);
	ALPHA = 1.0;
}
