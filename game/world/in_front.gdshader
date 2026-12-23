shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, ambient_light_disabled;
// Real people and the player's own hands inside the scene (InFront): the
// camera's picture of them once more, at the distance they really are, so
// that they hide what is behind them and are hidden by what is in front.

uniform sampler2D luma : filter_linear, repeat_disable;
uniform sampler2D chroma : filter_linear, repeat_disable;
// Who is there (red) and how far away (green): see TableLink.near.
uniform sampler2D near : filter_linear, repeat_disable;
uniform sampler2D near_points : filter_nearest, repeat_disable;
// How a point on the screen finds its place in the picture.
uniform vec2 across = vec2(1.0, 0.0);
uniform vec2 down = vec2(0.0, 1.0);
uniform vec2 corner = vec2(0.0, 0.0);
// The nearest and furthest distance there is a number for, in metres, and
// how many of the scene's metres one of theirs is.
uniform vec2 reach = vec2(0.15, 12.0);
uniform float bigger = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 0.0, 1.0);
}

void fragment() {
	vec2 at = across * SCREEN_UV.x + down * SCREEN_UV.y + corner;
	vec2 point = 0.75 / vec2(textureSize(near, 0));
	float there = (texture(near, at + point).r + texture(near, at - point).r
		+ texture(near, at + vec2(point.x, -point.y)).r + texture(near, at + vec2(-point.x, point.y)).r) * 0.25;
	float code = texture(near_points, at).g * 255.0;
	if (there < 0.5 || code < 0.5) {
		discard;
	}
	float metres = reach.x * pow(reach.y / reach.x, (code - 1.0) / 254.0) * bigger;
	vec4 place = PROJECTION_MATRIX * vec4(0.0, 0.0, -metres, 1.0);
	DEPTH = clamp(place.z / place.w * 0.5 + 0.5, 0.0, 1.0);
	float bright = texture(luma, at).r;
	vec2 tint = texture(chroma, at).rg - vec2(0.5);
	vec3 seen = clamp(vec3(bright + 1.402 * tint.g, bright - 0.3441 * tint.r - 0.7141 * tint.g, bright + 1.772 * tint.r), 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? seen : mix(pow((seen + vec3(0.055)) / 1.055, vec3(2.4)), seen / 12.92, lessThan(seen, vec3(0.04045)));
}
