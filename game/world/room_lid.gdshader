shader_type spatial;
// A room's ceiling and its front wall (RoomLid): painted in the colours of
// the vertices, the same from every side, and dimmed with the room's light.
render_mode unshaded, shadows_disabled, fog_disabled;

uniform vec3 tint = vec3(1.0);

void fragment() {
	// A lamp (UV.x) stays bright when the room is dimmed.
	ALBEDO = COLOR.rgb * mix(tint, max(tint, vec3(0.72)), UV.x);
}
