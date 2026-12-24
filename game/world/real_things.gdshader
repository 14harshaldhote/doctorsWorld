shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, fog_disabled;
// Real things in front of the scene (RealThings): a sheet that stands where
// they are, with the camera's newest picture on it. The phone needs about a
// tenth of a second to tell where they are, so the sheet stands in the room as
// it was then, and the picture is always today's: nothing lags behind.

uniform sampler2D luma : filter_linear, repeat_disable;
uniform sampler2D chroma : filter_linear, repeat_disable;
// What is a thing (red) and how far away it is, a little past its edge too
// (green): see TableLink.fronts.
uniform sampler2D things : filter_linear, repeat_disable;
uniform sampler2D things_points : filter_nearest, repeat_disable;
// How a point on the screen finds its place in the picture.
uniform vec2 across = vec2(1.0, 0.0);
uniform vec2 down = vec2(0.0, 1.0);
uniform vec2 corner = vec2(0.0, 0.0);
// The picture they were found in: from there to where the phone is now, and
// its focal lengths and middle, as shares of its width and height.
uniform mat4 since;
uniform vec4 lens = vec4(0.87, 1.15, 0.5, 0.5);
uniform vec2 reach = vec2(0.15, 12.0);
uniform float bigger = 1.0;
// Where they stop to count (metres from the phone): behind the scene there is
// nothing for them to hide, and walls are out there.
uniform float until = 100.0;
uniform float shown = 1.0;
// They lean towards the player a little: the distance is a few parts in a
// hundred out, and a mug with the ward's floor showing through its foot looks
// worse than one that stands a finger's breadth further forward.
uniform float leans = 0.955;
// Where the player has to touch something, as shares of the screen (middle,
// half size): there the thing in front is like glass.
uniform int how_many = 0;
uniform vec4 open[4];

varying vec2 place;
varying float there;

void vertex() {
	place = UV;
	float code = floor(textureLod(things_points, UV, 0.0).g * 255.0 + 0.5);
	float metres = reach.x * pow(reach.y / reach.x, (code - 1.0) / 254.0);
	there = code > 0.5 ? 1.0 - smoothstep(until * 0.94, until, metres) : 0.0;
	vec3 then = vec3((UV.x - lens.z) / lens.x, (lens.w - UV.y) / lens.y, -1.0) * metres * bigger;
	vec3 now = (since * vec4(then, 1.0)).xyz;
	vec4 at = PROJECTION_MATRIX * vec4(now, 1.0);
	vec4 nearer = PROJECTION_MATRIX * vec4(now * leans, 1.0);
	at.z = nearer.z / nearer.w * at.w;
	// No distance, no sheet.
	POSITION = code > 0.5 ? at : vec4(0.0, 0.0, 0.0, -1.0);
}

void fragment() {
	vec2 point = 0.75 / vec2(textureSize(things, 0));
	float thing = (texture(things, place + point).r + texture(things, place - point).r
		+ texture(things, place + vec2(point.x, -point.y)).r + texture(things, place + vec2(-point.x, point.y)).r) * 0.25;
	float solid = smoothstep(0.35, 0.65, thing) * there * shown;
	for (int index = 0; index < how_many; index++) {
		vec2 off = (SCREEN_UV - open[index].xy) / max(open[index].zw, vec2(0.001));
		solid *= mix(0.12, 1.0, smoothstep(0.8, 1.5, length(off)));
	}
	if (solid < 0.004) {
		discard;
	}
	vec2 at = across * SCREEN_UV.x + down * SCREEN_UV.y + corner;
	float bright = texture(luma, at).r;
	vec2 tint = texture(chroma, at).rg - vec2(0.5);
	vec3 seen = clamp(vec3(bright + 1.402 * tint.g, bright - 0.3441 * tint.r - 0.7141 * tint.g, bright + 1.772 * tint.r), 0.0, 1.0);
	ALBEDO = OUTPUT_IS_SRGB ? seen : mix(pow((seen + vec3(0.055)) / 1.055, vec3(2.4)), seen / 12.92, lessThan(seen, vec3(0.04045)));
	ALPHA = solid;
}
