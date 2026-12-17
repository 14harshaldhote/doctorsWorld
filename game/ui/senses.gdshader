// What the doctor's own eyes are doing (1.27.0), drawn over the world and
// under every panel, button and line of text, so those always stay sharp.
// Every setting runs from 0 (nothing) to 1. SensesView sets them; see
// Senses and Faint for what sets them and when.
shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
// Out of focus everywhere, and more so towards the edges.
uniform float blur = 0.0;
uniform float edge_blur = 0.0;
// The two eyes not lining up: a second, fainter image beside the first.
uniform float ghost = 0.0;
// Colour draining (the edges go first), contrast going to a pale haze, light going.
uniform float grey = 0.0;
uniform float wash = 0.0;
uniform float dim = 0.0;
// The edges closing in on the middle: at 1 there is nothing left to see.
uniform float tunnel = 0.0;
// Specks of light where the tunnel closes (seeing stars).
uniform float sparkle = 0.0;
// A headache's throb, already shaped in time with the heart.
uniform float pulse = 0.0;
// Eyelids (1 is shut), and how much light comes through them (dark red).
uniform float lids = 0.0;
uniform float lid_glow = 0.0;
// Out cold.
uniform float black = 0.0;
uniform float aspect = 1.78;
uniform float clock = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 seen(vec2 uv, float lod) {
	return textureLod(screen, clamp(uv, vec2(0.001), vec2(0.999)), lod).rgb;
}

void fragment() {
	vec2 at = UV;
	vec2 middle = (at - 0.5) * vec2(aspect, 1.0);
	// 0 in the middle of the screen, 1 in its corners.
	float r = length(middle) / length(vec2(aspect, 1.0) * 0.5);

	// Out of focus: a smaller copy of the picture (its mip level), softened
	// with four taps round it so the big levels don't look blocky.
	float focus = clamp(blur + edge_blur * smoothstep(0.2, 0.95, r) + pulse * 0.3 * smoothstep(0.35, 1.0, r), 0.0, 1.0);
	float lod = focus * 6.0;
	vec3 colour;
	if (lod < 0.05) {
		colour = seen(SCREEN_UV, 0.0);
	} else {
		vec2 spread = SCREEN_PIXEL_SIZE * exp2(lod) * 0.7;
		colour = seen(SCREEN_UV, lod) * 0.36;
		colour += seen(SCREEN_UV + vec2(spread.x, spread.y * 0.4), lod) * 0.16;
		colour += seen(SCREEN_UV + vec2(-spread.x * 0.4, spread.y), lod) * 0.16;
		colour += seen(SCREEN_UV + vec2(-spread.x, -spread.y * 0.4), lod) * 0.16;
		colour += seen(SCREEN_UV + vec2(spread.x * 0.4, -spread.y), lod) * 0.16;
	}
	if (ghost > 0.001) {
		colour = mix(colour, seen(SCREEN_UV + vec2(0.02, 0.005) * ghost, lod + 0.5), 0.42 * ghost);
	}

	// Colour drains from the edges in; then the contrast; then the light.
	float luma = dot(colour, vec3(0.299, 0.587, 0.114));
	colour = mix(colour, vec3(luma), clamp(grey * (0.6 + 0.8 * r), 0.0, 1.0));
	colour = mix(colour, vec3(0.55 + 0.25 * luma), wash * 0.6);
	colour *= 1.0 - dim * 0.85;

	// The tunnel: its rim closes in, soft and a little ragged, and the
	// headache's throb squeezes it on each beat.
	float angle = atan(middle.y, middle.x);
	float ragged = (sin(angle * 7.0 + clock * 0.9) + sin(angle * 13.0 - clock * 1.3)) * 0.0125 * tunnel;
	float open = mix(1.15, -0.05, tunnel) - pulse * 0.08;
	float soft = mix(0.55, 0.16, tunnel);
	float shade = smoothstep(open - soft, open, r + ragged);
	// Outside it a dark grey murk, not the black of night, until the light
	// itself goes (dim).
	vec3 murk = vec3(0.12, 0.118, 0.115) * (0.55 + 0.45 * luma) * (1.0 - dim);
	colour = mix(colour, murk, shade);

	// Seeing stars: tiny specks of light that come and go in the ring where
	// the tunnel closes.
	if (sparkle > 0.001) {
		vec2 grid = vec2(aspect, 1.0) * 46.0;
		vec2 cell = floor(at * grid);
		float seed = hash12(cell);
		vec2 centre = (cell + 0.5 + (vec2(hash12(cell + 3.1), hash12(cell + 7.7)) - 0.5) * 0.6) / grid;
		float speck = smoothstep(0.38, 0.0, length((at - centre) * grid));
		float twinkle = pow(max(0.0, sin(clock * (3.0 + seed * 9.0) + seed * 40.0)), 8.0);
		float ring = smoothstep(open - soft - 0.05, open - soft * 0.55, r) * (1.0 - smoothstep(open - soft * 0.25, open + 0.06, r));
		colour += vec3(0.9, 0.93, 1.0) * speck * twinkle * step(0.9, seed) * ring * sparkle * 1.4;
	}

	// Eyelids: the top one comes further down than the bottom one comes up,
	// both curved like an eye, soft at the rim. Shut, they glow a dark red
	// where light comes through.
	if (lids > 0.001) {
		float x = (at.x - 0.5) * aspect;
		float top = lids * 0.56 + x * x * 0.15 * lids;
		float bottom = 1.0 - lids * 0.5 - x * x * 0.12 * lids;
		float shut = max(1.0 - smoothstep(top - 0.04, top + 0.01, at.y), smoothstep(bottom - 0.01, bottom + 0.04, at.y));
		shut = max(shut, smoothstep(0.93, 1.0, lids));
		vec3 inside = vec3(0.2, 0.045, 0.035) * (0.45 + 0.55 * luma) * lid_glow;
		colour = mix(colour, inside, shut);
	}

	colour = mix(colour, vec3(0.0), black);
	COLOR = vec4(colour, 1.0);
}
