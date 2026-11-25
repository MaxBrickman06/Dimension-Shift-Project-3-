shader_type sky;
// The sky from the art design: blue, with puffy white clouds and a bright sun with rays.
// The sun is drawn low in the sky on the side the level's sun light comes from.
// Levels float in the air, so below the horizon there's more blue sky and a sea of clouds.
// No TIME here on purpose: a still sky lets Godot work out the sky's lighting just once.

uniform vec3 top_color : source_color = vec3(0.2, 0.46, 0.9);
uniform vec3 horizon_color : source_color = vec3(0.66, 0.83, 0.98);
uniform vec3 bottom_color : source_color = vec3(0.4, 0.62, 0.92);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.3);
uniform float sun_radius = 0.07;
// Radians above the horizon the sun is drawn at.
uniform float sun_elevation = 0.3;
uniform float cloud_cover = 0.52;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// Puffy clouds on a flat layer seen along `dir`; returns how much cloud (0..1) and, in `shade`,
// how far into the cloud we are (edges a little grey, like a drawn outline softened).
float clouds(vec3 dir, float height, out float shade) {
	vec2 uv = dir.xz / (abs(dir.y) + 0.12) * height;
	float n = fbm(uv * 0.55);
	// Big rounded blobs: threshold the noise with a soft but short edge.
	float cover = smoothstep(cloud_cover, cloud_cover + 0.05, n);
	shade = smoothstep(cloud_cover + 0.05, cloud_cover + 0.2, n);
	// Fade out toward the horizon, where they'd squash into noise.
	return cover * smoothstep(0.02, 0.18, abs(dir.y));
}

void sky() {
	vec3 d = EYEDIR;
	vec3 col;
	if (d.y >= 0.0) {
		col = mix(horizon_color, top_color, pow(d.y, 0.55));
	} else {
		col = mix(horizon_color, bottom_color, pow(-d.y, 0.6));
	}

	float shade;
	float cover = clouds(d, d.y >= 0.0 ? 1.0 : 1.6, shade);
	vec3 cloud = mix(vec3(0.82, 0.86, 0.93), vec3(1.0), shade);
	col = mix(col, cloud, cover * (d.y >= 0.0 ? 0.95 : 0.85));

	if (LIGHT0_ENABLED) {
		// Drawn low in the sky (sun_elevation) in the direction the light comes from, so it's
		// actually on screen during play; shadows still fall away from it.
		vec3 flat_dir = normalize(vec3(LIGHT0_DIRECTION.x, 0.0, LIGHT0_DIRECTION.z) + vec3(0.0001));
		vec3 s = normalize(flat_dir * cos(sun_elevation) + vec3(0.0, sin(sun_elevation), 0.0));
		float dist = distance(d, s);
		// Glow around the sun, then the disc on top, then short rays.
		col += sun_color * 0.35 * exp(-dist * 9.0);
		vec3 side = normalize(cross(s, abs(s.y) < 0.99 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0)));
		vec3 up = cross(side, s);
		float angle = atan(dot(d, up), dot(d, side));
		float ray = step(0.5, fract(angle * 12.0 / 6.2831853)) * step(sun_radius * 1.35, dist) * step(dist, sun_radius * 2.1);
		col = mix(col, sun_color, ray * 0.85);
		if (dist < sun_radius) {
			col = mix(sun_color, vec3(1.0, 0.97, 0.8), smoothstep(sun_radius, 0.0, dist) * 0.6);
		}
	}
	COLOR = col;
}
