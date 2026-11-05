shader_type spatial;
// One-way platforms: diagonal stripes of the platform's color with empty gaps between them,
// like Minecraft's world border, plus a solid frame around every face so the box's shape reads.
// The stripes drift slowly. The box is unrotated, so local coordinates line up with the world.
render_mode cull_disabled;

uniform vec4 stripe_color : source_color = vec4(0.55, 0.6, 0.7, 1.0);
uniform vec3 box_size = vec3(4.0, 1.0, 4.0);
// World units from one stripe to the next; half of that is color, half is empty.
uniform float period = 0.7;
uniform float edge_width = 0.07;
uniform float drift_speed = 0.12;

varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv;
	vec2 half_size;
	if (n.x > n.y && n.x > n.z) {
		uv = local_pos.zy;
		half_size = box_size.zy * 0.5;
	} else if (n.y > n.z) {
		uv = local_pos.xz;
		half_size = box_size.xz * 0.5;
	} else {
		uv = local_pos.xy;
		half_size = box_size.xy * 0.5;
	}
	bool edge = any(greaterThan(abs(uv), half_size - edge_width));
	float stripe = fract((uv.x + uv.y) / period - TIME * drift_speed);
	if (!edge && stripe > 0.5) {
		discard;
	}
	// Inside faces seen through the gaps are drawn slightly darker so the depth reads.
	ALBEDO = FRONT_FACING ? stripe_color.rgb : stripe_color.rgb * 0.7;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ROUGHNESS = 0.75;
}
