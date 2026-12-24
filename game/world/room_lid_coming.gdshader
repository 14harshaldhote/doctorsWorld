shader_type spatial;
// A room's ceiling and its front wall (RoomLid): painted in the colours of
// the vertices, the same from every side, and dimmed with the room's light.
// This one is for the moment it comes or goes.
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_always;

uniform vec3 tint = vec3(1.0);
uniform float shown = 1.0;

void fragment() {
	// A lamp (UV.x) stays bright when the room is dimmed.
	ALBEDO = COLOR.rgb * mix(tint, max(tint, vec3(0.72)), UV.x);
	ALPHA = shown;
}
