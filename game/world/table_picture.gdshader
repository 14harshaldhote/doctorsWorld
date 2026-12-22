shader_type canvas_item;
// The phone's camera picture behind the model (TableView). It arrives as
// brightness and colour, the way the phone's camera makes it.

uniform sampler2D luma : filter_linear, repeat_disable;
uniform sampler2D chroma : filter_linear, repeat_disable;
// How a point on the screen finds its place in the picture.
uniform vec2 across = vec2(1.0, 0.0);
uniform vec2 down = vec2(0.0, 1.0);
uniform vec2 corner = vec2(0.0, 0.0);
uniform bool ready = false;
// How much of the picture shows: less than all of it only over the scene.
uniform float show : hint_range(0.0, 1.0) = 1.0;
// Real people, always in front: the middle and half the size of each, as
// shares of the screen.
uniform vec4 people[4];
uniform int how_many = 0;

void fragment() {
	vec2 at = across * UV.x + down * UV.y + corner;
	float bright = texture(luma, at).r;
	vec2 tint = texture(chroma, at).rg - vec2(0.5);
	vec3 seen = vec3(bright + 1.402 * tint.g, bright - 0.3441 * tint.r - 0.7141 * tint.g, bright + 1.772 * tint.r);
	float there = show;
	for (int one = 0; one < how_many; one++) {
		vec2 off = abs(UV - people[one].xy) / max(people[one].zw, vec2(0.001));
		there = max(there, 1.0 - smoothstep(0.8, 1.15, pow(pow(off.x, 3.0) + pow(off.y, 3.0), 0.3333)));
	}
	COLOR = vec4(ready ? clamp(seen, 0.0, 1.0) : vec3(0.05, 0.08, 0.09), there);
}
