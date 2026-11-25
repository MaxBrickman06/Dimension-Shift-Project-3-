shader_type spatial;
// Procedural looks for platforms (see Platform.material), drawn in the box's own coordinates so
// the pattern stays the same size whatever the box's size:
//   1 = grass: a grass layer with a zig-zag edge over dirt with pebbles.
//   2 = metal: a beam: solid flanges along the top and bottom of each side with diagonal
//       truss bracing between them, over riveted plates on the top and bottom.
//   3 = brick: staggered bricks of slightly varied colour, a few odd ones, and vines hanging
//       from the top edge, with moss on top.
//   4 = ice: pale blue with white scratches and little frozen bubbles, glossy, faint glow.
//   5 = honey: amber with bubbles, darker blobs and specks, wet-looking, warm glow.
// The box is unrotated, so local coordinates line up with the world.

uniform int kind = 1;
uniform vec4 base_color : source_color = vec4(0.35, 0.7, 0.3, 1.0);
uniform vec4 dirt_color : source_color = vec4(0.45, 0.28, 0.15, 1.0);
uniform vec3 box_size = vec3(4.0, 1.0, 4.0);
// Varies the random details from one platform to the next.
uniform float seed = 0.0;

varying vec3 local_pos;
varying vec3 local_normal;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21) + seed * 0.137);
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

// Round dots on a jittered grid: returns 1 inside a dot. `cell` is the grid size.
float dots(vec2 p, float cell, float radius, float chance, float salt) {
	vec2 id = floor(p / cell);
	vec2 jitter = vec2(hash(id + salt), hash(id + salt + 7.1)) * 0.6 + 0.2;
	vec2 center = (id + jitter) * cell;
	return (hash(id + salt + 3.3) < chance && length(p - center) < radius) ? 1.0 : 0.0;
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

// --- Grass -------------------------------------------------------------------------------------

vec3 grass_side(vec2 uv, vec2 half_size) {
	float from_top = half_size.y - uv.y;
	float layer = min(0.32, box_size.y * 0.4);
	// Zig-zag ("VVVV") edge between grass and dirt.
	float zig = abs(fract(uv.x * 2.6) - 0.5) * 0.24;
	if (from_top < layer + zig - 0.06) {
		float shade = 0.88 + 0.12 * noise(uv * 6.0);
		return base_color.rgb * shade;
	}
	vec3 dirt = dirt_color.rgb * (0.9 + 0.15 * noise(uv * 4.0));
	if (dots(uv, 0.32, 0.035, 0.45, 1.0) > 0.5) {
		return mix(dirt, vec3(0.95, 0.93, 0.88), 0.8);  // Pale pebbles.
	}
	if (dots(uv + 0.11, 0.4, 0.045, 0.35, 5.0) > 0.5) {
		return dirt * 0.62;  // Dark specks.
	}
	return dirt;
}

vec3 grass_top(vec2 uv) {
	float n = noise(uv * 1.7) * 0.6 + noise(uv * 7.0) * 0.4;
	vec3 c = base_color.rgb * (0.7 + 0.26 * n);  // A little darker than the sides: the sun hits it.
	if (dots(uv, 0.45, 0.06, 0.25, 9.0) > 0.5) {
		c = mix(c, base_color.rgb * 1.25, 0.6);  // Lighter grass patches.
	}
	return c;
}

// --- Metal -------------------------------------------------------------------------------------

float line_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}

vec3 metal_side(vec2 uv, vec2 half_size, out float metallic) {
	metallic = 0.75;
	float flange = min(0.16, half_size.y * 0.35);
	float from_top = half_size.y - uv.y;
	float from_bottom = uv.y + half_size.y;
	vec3 c = base_color.rgb;
	if (from_top < flange || from_bottom < flange) {
		// Flanges, with a rivet every so often and a darker line along their inner edge.
		float rivet = length(vec2(fract(uv.x / 0.5) - 0.5, (min(from_top, from_bottom) - flange * 0.5) / 0.5));
		if (rivet < 0.06) {
			return c * 1.25;
		}
		if (min(from_top, from_bottom) > flange - 0.025) {
			return c * 0.6;
		}
		return c;
	}
	// Truss: zig-zag bracing between the flanges.
	float inner = max(half_size.y * 2.0 - flange * 2.0, 0.05);
	float panel = max(inner * 1.1, 0.35);
	float x = uv.x + half_size.x;
	float k = floor(x / panel);
	float lo = -half_size.y + flange;
	float hi = half_size.y - flange;
	vec2 a = vec2(k * panel, mod(k, 2.0) < 0.5 ? lo : hi);
	vec2 b = vec2((k + 1.0) * panel, mod(k, 2.0) < 0.5 ? hi : lo);
	float d = line_dist(vec2(x, uv.y), a, b);
	float width = min(0.06, inner * 0.18);
	if (d < width) {
		return c * 0.95;
	}
	// Shadowy gap behind the bracing.
	metallic = 0.3;
	return c * 0.22;
}

vec3 metal_plate(vec2 uv, out float metallic) {
	metallic = 0.75;
	vec3 c = base_color.rgb * (0.92 + 0.08 * noise(vec2(uv.x * 40.0, uv.y * 0.5)));  // Brushed.
	vec2 cell = fract(uv / 1.0);
	if (min(cell.x, cell.y) < 0.02) {
		return c * 0.65;  // Seams between plates.
	}
	vec2 corner = abs(cell - 0.5);
	if (length(corner - vec2(0.42)) < 0.035) {
		return c * 1.25;  // Rivets.
	}
	return c;
}

// --- Brick -------------------------------------------------------------------------------------

vec3 bricks(vec2 uv, out float mortar) {
	vec2 brick = vec2(0.5, 0.25);
	float row = floor(uv.y / brick.y);
	float x = uv.x / brick.x + (mod(row, 2.0) < 0.5 ? 0.0 : 0.5);
	vec2 id = vec2(floor(x), row);
	vec2 f = vec2(fract(x) * brick.x, fract(uv.y / brick.y) * brick.y);
	mortar = (f.x < 0.03 || f.y < 0.03) ? 1.0 : 0.0;
	float h = hash(id);
	vec3 c = base_color.rgb * (0.8 + 0.3 * h);
	if (h > 0.93) {
		c = base_color.rgb * 0.55;  // The odd dark brick.
	} else if (h < 0.06) {
		c = mix(base_color.rgb, vec3(0.8, 0.75, 0.65), 0.45);  // ...and a pale one.
	}
	c *= 0.92 + 0.1 * noise(uv * 9.0);
	return c;
}

// Vines hanging from the top edge: 1 on a vine or leaf.
float vine(vec2 uv, vec2 half_size) {
	float column = 0.9;
	float id = floor((uv.x + 100.0) / column);
	float h = hash(vec2(id, 17.0));
	if (h > 0.55) {
		return 0.0;
	}
	float from_top = half_size.y - uv.y;
	float length_down = mix(0.25, half_size.y * 2.0, hash(vec2(id, 3.0)));
	if (from_top > length_down) {
		return 0.0;
	}
	float center = (id + 0.3 + 0.4 * hash(vec2(id, 9.0))) * column - 100.0;
	float x = center + 0.1 * sin(from_top * 7.0 + h * 20.0);
	if (abs(uv.x - x) < 0.025) {
		return 1.0;
	}
	// Leaves: little blobs off alternate sides.
	float step_y = 0.22;
	float k = floor(from_top / step_y);
	float side = mod(k, 2.0) < 0.5 ? -1.0 : 1.0;
	vec2 leaf = vec2(x + side * 0.07, half_size.y - (k + 0.5) * step_y);
	return length((uv - leaf) * vec2(1.0, 1.6)) < 0.055 ? 1.0 : 0.0;
}

// --- Ice and honey -----------------------------------------------------------------------------

// Short straight marks on a jittered grid, tilted one way or the other: 1 on a mark.
float scratches(vec2 p, float cell, float len, float salt) {
	vec2 id = floor(p / cell);
	if (hash(id + salt) > 0.55) {
		return 0.0;
	}
	vec2 center = (id + 0.3 + 0.4 * vec2(hash(id + salt + 1.0), hash(id + salt + 2.0))) * cell;
	float angle = (hash(id + salt + 3.0) < 0.5 ? 0.6 : 2.5) + (hash(id + salt + 4.0) - 0.5) * 0.4;
	vec2 dir = vec2(cos(angle), sin(angle));
	return line_dist(p, center - dir * len * 0.5, center + dir * len * 0.5) < 0.012 ? 1.0 : 0.0;
}

// Thin circle outlines on a jittered grid: 1 on a ring.
float rings(vec2 p, float cell, float radius, float chance, float salt) {
	vec2 id = floor(p / cell);
	if (hash(id + salt) > chance) {
		return 0.0;
	}
	vec2 center = (id + 0.3 + 0.4 * vec2(hash(id + salt + 1.0), hash(id + salt + 2.0))) * cell;
	float r = radius * (0.6 + 0.8 * hash(id + salt + 5.0));
	return abs(length(p - center) - r) < 0.014 ? 1.0 : 0.0;
}

vec3 ice(vec2 uv) {
	vec3 c = base_color.rgb * (0.62 + 0.14 * noise(uv * 2.5));
	if (scratches(uv, 0.42, 0.16, 11.0) > 0.5 || scratches(uv + 0.2, 0.7, 0.24, 23.0) > 0.5) {
		return mix(c, vec3(1.0), 0.85);
	}
	if (rings(uv, 0.6, 0.04, 0.3, 31.0) > 0.5) {
		return mix(c, vec3(1.0), 0.75);
	}
	if (dots(uv, 0.25, 0.018, 0.3, 37.0) > 0.5) {
		return c * 0.8;
	}
	return c;
}

vec3 honey(vec2 uv) {
	vec3 c = base_color.rgb * (0.88 + 0.2 * noise(uv * 3.0));
	// Darker drips and blobs.
	if (noise(uv * 2.2 + 7.0) > 0.68) {
		c = mix(c, vec3(0.62, 0.28, 0.02), 0.55);
	}
	if (rings(uv, 0.5, 0.06, 0.5, 41.0) > 0.5) {
		return mix(c, vec3(1.0, 0.85, 0.35), 0.8);  // Bubbles.
	}
	if (dots(uv, 0.3, 0.025, 0.4, 43.0) > 0.5) {
		return vec3(0.95, 0.55, 0.12);  // Orange specks.
	}
	if (dots(uv + 0.13, 0.22, 0.012, 0.5, 47.0) > 0.5) {
		return mix(c, vec3(1.0, 0.9, 0.5), 0.6);
	}
	return c;
}

void fragment() {
	vec3 n = abs(local_normal);
	vec2 uv;
	vec2 half_size;
	bool top = false;
	bool bottom = false;
	if (n.y > n.x && n.y > n.z) {
		uv = local_pos.xz;
		half_size = box_size.xz * 0.5;
		top = local_normal.y > 0.0;
		bottom = !top;
	} else if (n.x > n.z) {
		uv = local_pos.zy;
		half_size = box_size.zy * 0.5;
	} else {
		uv = local_pos.xy;
		half_size = box_size.xy * 0.5;
	}
	vec3 c;
	float metallic = 0.0;
	float roughness = 0.85;
	if (kind == 1) {
		c = top ? grass_top(uv) : (bottom ? dirt_color.rgb * 0.85 : grass_side(uv, half_size));
	} else if (kind == 2) {
		c = (top || bottom) ? metal_plate(uv, metallic) : metal_side(uv, half_size, metallic);
		roughness = 0.4;
	} else if (kind == 4) {
		c = ice(uv);
		roughness = 0.25;
		SPECULAR = 0.5;
		CLEARCOAT = 0.35;
		CLEARCOAT_ROUGHNESS = 0.15;
		EMISSION = vec3(0.2, 0.45, 0.8) * 0.06;
	} else if (kind == 5) {
		c = honey(uv);
		roughness = 0.32;
		SPECULAR = 0.6;
		CLEARCOAT = 0.3;
		EMISSION = vec3(0.6, 0.25, 0.0) * 0.15;
	} else {
		float mortar;
		c = bricks(uv, mortar);
		if (mortar > 0.5) {
			c = vec3(0.62, 0.6, 0.56);
		}
		vec3 leaf_green = vec3(0.22, 0.52, 0.2);
		if (top) {
			// Moss patches on top.
			if (noise(uv * 1.3) > 0.62) {
				c = mix(c, leaf_green, 0.75);
			}
		} else if (!bottom && vine(uv, half_size) > 0.5) {
			c = leaf_green * (0.85 + 0.3 * hash(floor(uv * 10.0)));
		}
	}
	ALBEDO = c;
	METALLIC = metallic;
	ROUGHNESS = roughness;
}
