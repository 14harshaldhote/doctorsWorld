shader_type canvas_item;
// A still of the screen that falls away in pieces, from one place outwards
// (Crossing).

uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform vec2 from = vec2(0.5, 0.55);
uniform float wide = 1.78;
uniform bool calm = false;

// Pieces down the screen, and how far the edge of the falling part reaches.
const float PIECES = 9.0;
const float EDGE = 0.55;

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	if (calm) {
		COLOR = vec4(texture(TEXTURE, UV).rgb, 1.0 - gone);
	} else {
		vec2 across = vec2(PIECES * wide, PIECES);
		vec2 at = UV * across;
		vec2 cell = floor(at);
		vec2 part = fract(at);
		bool upper = part.x + part.y > 1.0;
		vec2 middle = upper ? vec2(0.6667) : vec2(0.3333);
		vec2 off = ((cell + middle) / across - from) * vec2(wide, 1.0);
		float luck = chance(cell + (upper ? vec2(0.37, 0.71) : vec2(0.0)));
		float furthest = length(max(from, vec2(1.0) - from) * vec2(wide, 1.0));
		float fallen = clamp((gone * (furthest + EDGE + 0.2) - length(off) - luck * 0.2) / EDGE, 0.0, 1.0);
		float size = 1.0 - fallen * fallen;
		vec2 there = middle + (part - middle) / max(size, 0.001);
		bool on_it = there.x >= 0.0 && there.y >= 0.0 && there.x <= 1.0 && there.y <= 1.0
			&& (upper ? there.x + there.y >= 1.0 : there.x + there.y <= 1.0);
		vec3 seen = texture(TEXTURE, clamp((cell + there) / across, vec2(0.0), vec2(1.0))).rgb;
		// A piece catches the light as it turns.
		COLOR = vec4(mix(seen, vec3(0.72, 0.96, 0.9), 0.35 * smoothstep(0.0, 0.5, fallen)), on_it && size > 0.02 ? 1.0 : 0.0);
	}
}
