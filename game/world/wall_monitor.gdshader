shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
// A bedside monitor on the wall: three traces drawn as they come, from left
// to right, with a gap running ahead of the newest beat. With nobody on the
// trolley only a small light blinks.

uniform float pulse = 80.0;
uniform float breaths = 16.0;
uniform float someone : hint_range(0.0, 1.0) = 0.0;

const vec3 DARK = vec3(0.055, 0.095, 0.11);

float bump(float at, float middle, float wide) {
	float d = (at - middle) / wide;
	return exp(-d * d);
}

// One heartbeat, at 0 to 1 of its time.
float beat(float at) {
	return 0.16 * bump(at, 0.16, 0.035) - 0.16 * bump(at, 0.27, 0.012) + 1.0 * bump(at, 0.30, 0.014)
		- 0.28 * bump(at, 0.335, 0.014) + 0.26 * bump(at, 0.56, 0.05);
}

float line(float y, float wanted, float slope) {
	return 1.0 - smoothstep(0.010, 0.022, abs(y - wanted) / sqrt(1.0 + slope * slope));
}

void fragment() {
	vec2 at = vec2(UV.x, 1.0 - UV.y);
	float shown = 4.0;
	float sweep = fract(TIME / shown);
	float ago = fract(sweep - at.x);
	float when = floor(TIME / shown) * shown + at.x * shown - (at.x > sweep ? shown : 0.0);
	float gap = smoothstep(0.93, 0.955, ago);
	float faded = mix(1.0, 0.45, ago) * (1.0 - gap);
	float heart = fract(when * pulse / 60.0);
	float step_ = 0.004;
	float ecg = 0.68 + 0.22 * beat(heart);
	float ecg_next = 0.68 + 0.22 * beat(fract((when + step_ * shown) * pulse / 60.0));
	float wave = 0.36 + 0.10 * (pow(max(sin(heart * 3.1416), 0.0), 3.0) + 0.3 * bump(heart, 0.72, 0.09));
	float air = 0.14 + 0.06 * sin(when * breaths / 60.0 * 6.2832);
	vec3 light = DARK;
	light += vec3(0.33, 0.95, 0.52) * line(at.y, ecg, clamp((ecg_next - ecg) / step_, -14.0, 14.0)) * faded;
	light += vec3(0.36, 0.78, 0.98) * line(at.y, wave, 1.2) * faded;
	light += vec3(0.98, 0.82, 0.34) * line(at.y, air, 0.6) * faded;
	vec3 idle = DARK * 0.7 + vec3(0.9, 0.62, 0.2) * step(length((at - vec2(0.92, 0.12)) * vec2(1.4, 1.0)), 0.035) * step(0.5, fract(TIME * 0.4));
	ALBEDO = mix(idle, light, someone);
}
