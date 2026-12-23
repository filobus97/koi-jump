shader_type canvas_item;
// Bends the painted koi / fish / frog / dragon (a small grid mesh, vertices in game pixels),
// flutters its fins, grows the gold leaf and draws a light rim round the ink
// contour (a heavier dark and light outline for high contrast).

uniform sampler2D gold_tex : filter_linear; // r = light/dark, g = when it appears
uniform float gold = 0.0;
uniform float phase = 0.0;        // animation clock, seconds
uniform float head_y = -35.0;     // where the bending starts
uniform float body_len = 63.0;
uniform float tail_y = 28.0;      // where the tail swing starts
uniform float tail_len = 30.0;
uniform float tail_bend = 8.0;
uniform float sway = 4.0;         // side wave amplitude
uniform float waves = 3.5;        // radians of wave along the body
uniform float serpent = 0.0;      // 1 = the whole long body waves
uniform float flap = 0.16;        // fin flutter
uniform float body_half = 14.0;   // wider than this is fin, leg or whisker
uniform float kick = 0.0;         // frog: stretches (+) or tucks (-) what is behind tail_y
uniform float shimmer = 1.0;
uniform float outline = 0.0;      // 1 = high contrast

varying vec4 tint;

void vertex() {
	tint = COLOR;
	float t = clamp((VERTEX.y - head_y) / body_len, 0.0, 1.25);
	float ramp = mix(t, smoothstep(0.02, 0.5, t), serpent);
	float amp = sway * ramp;
	float w = phase * 7.0 - t * waves;
	float tt = clamp((VERTEX.y - tail_y) / tail_len, 0.0, 1.2);
	float cx = sin(w) * amp + sin(phase * 8.0 - 1.0) * tail_bend * tt * tt;
	float slope = -cos(w) * amp * waves / body_len;
	vec2 side = normalize(vec2(1.0, -slope));
	float lx = VERTEX.x;
	float reach = max(abs(lx) - body_half, 0.0);
	// Legs and whiskers of the long dragons only slide sideways, so they are not sheared.
	float core = mix(lx, clamp(lx, -body_half, body_half), serpent);
	vec2 pos = vec2(cx + lx - core, VERTEX.y) + side * core;
	pos.y += sin(phase * 6.0 - t * 4.0) * reach * flap;
	pos.x += sign(lx) * sin(phase * 6.0 - t * 4.0 + 1.6) * reach * flap * 0.5;
	pos.y += max(VERTEX.y - tail_y, 0.0) * kick;
	pos.x -= sign(lx) * max(abs(lx) - 14.0, 0.0) * kick * 0.6;
	VERTEX = pos;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	float bright = smoothstep(0.55, 0.9, dot(c.rgb, vec3(0.3, 0.6, 0.1)));
	c.rgb = mix(c.rgb, c.rgb * vec3(1.05, 0.9, 0.58), gold * 0.45 * bright);
	vec4 leaf = texture(gold_tex, UV);
	if (leaf.a > 0.01 && leaf.g <= gold) {
		vec3 col = mix(vec3(0.66, 0.44, 0.1), vec3(1.0, 0.9, 0.52), leaf.r);
		col += shimmer * 0.4 * pow(max(sin(UV.y * 16.0 + UV.x * 5.0 - phase * 2.4), 0.0), 14.0);
		c.rgb = mix(c.rgb, col, leaf.a * 0.92);
	}
	if (c.a < 0.5) {
		// The textures have 3 texels per game pixel. Highest opacity found on a
		// near circle (dark line) and on a farther one (light rim).
		vec2 px = TEXTURE_PIXEL_SIZE * 3.0;
		float reach = outline > 0.5 ? 3.6 : 1.4;
		float close_a = 0.0;
		float wide_a = 0.0;
		for (int i = 0; i < 8; i++) {
			float ang = float(i) * 0.785398;
			vec2 dir = vec2(cos(ang), sin(ang)) * px;
			if (outline > 0.5) {
				close_a = max(close_a, texture(TEXTURE, UV + dir * 1.8).a);
			}
			wide_a = max(wide_a, texture(TEXTURE, UV + dir * reach).a);
		}
		if (outline > 0.5 && close_a > 0.5) {
			c = vec4(0.08, 0.07, 0.07, 1.0);
		} else if (wide_a > 0.5) {
			c = vec4(mix(vec3(1.0, 0.97, 0.9), c.rgb, c.a), max(c.a, 0.9));
		}
	}
	COLOR = c * tint;
}
