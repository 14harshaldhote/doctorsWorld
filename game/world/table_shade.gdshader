shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled;
// The soft shadow the model's base casts on a real table (TableView).

uniform vec2 edge = vec2(0.1, 0.1);

void fragment() {
	vec2 from_side = min(UV, vec2(1.0) - UV) / edge;
	float dark = smoothstep(0.0, 1.0, from_side.x) * smoothstep(0.0, 1.0, from_side.y);
	ALBEDO = vec3(0.0);
	ALPHA = 0.42 * dark;
}
