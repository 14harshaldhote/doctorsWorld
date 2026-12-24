// The round picture of an X-ray machine over the hip (XrayScreen): how much
// bone and flesh each ray went through, live, with its grain. x is towards the
// foot, y towards the doctor, 1 is the edge of the picture.
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

uniform vec2 shaft_from = vec2(-0.04, 0.34);
uniform vec2 shaft_to = vec2(0.9, 0.34);
uniform vec2 neck_from = vec2(0.08, 0.23);
// Where the neck ends at the break, and which way it was going.
uniform vec2 neck_to = vec2(-0.13, -0.08);
uniform vec2 along = vec2(-0.6, -0.8);
uniform vec2 head = vec2(-0.27, -0.23);
// Which way the ball's own bit of neck points, from the ball.
uniform vec2 stub = vec2(0.6, 0.8);
uniform vec2 socket = vec2(-0.27, -0.23);
uniform float head_radius = 0.27;
// How far the two halves of the break stand apart: 0 is closed.
uniform float gap = 0.0;
uniform float pelvis = 1.0;
uniform float lit = 1.0;

varying vec2 spot;

void vertex() {
	spot = UV * 2.0 - 1.0;
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float cloud(vec2 p) {
	vec2 whole = floor(p);
	vec2 part = fract(p);
	part = part * part * (3.0 - 2.0 * part);
	return mix(mix(hash(whole), hash(whole + vec2(1.0, 0.0)), part.x),
		mix(hash(whole + vec2(0.0, 1.0)), hash(whole + vec2(1.0, 1.0)), part.x), part.y);
}

float ball(vec2 p, vec2 middle, vec2 radius) {
	vec2 q = (p - middle) / radius;
	return sqrt(max(0.0, 1.0 - dot(q, q)));
}

// A bone is a pipe: brightest along its two edges.
float pipe(vec2 p, vec2 a, vec2 b, float ra, float rb, float hollow) {
	vec2 d = b - a;
	float t = clamp(dot(p - a, d) / dot(d, d), 0.0, 1.0);
	float r = mix(ra, rb, t);
	float f = length(p - a - d * t) / r;
	float outer = sqrt(max(0.0, 1.0 - f * f));
	float inner = sqrt(max(0.0, 1.0 - f * f / (hollow * hollow))) * hollow;
	return (outer - 0.68 * inner) * r * 6.5;
}

float jagged(float across) {
	return (abs(fract(across * 9.0) - 0.5) - 0.25) * 0.05 + (abs(fract(across * 23.0 + 0.3) - 0.5) - 0.25) * 0.022;
}

void fragment() {
	float edge = length(spot);
	if (edge > 1.0) {
		discard;
	}
	vec2 p = spot;
	vec2 side = vec2(-along.y, along.x);
	// Flesh: thick over the hip, thinner towards the skin on the doctor's side.
	float skin = 0.80 - 0.10 * p.x + 0.03 * sin(p.x * 3.0);
	float dense = 0.40 * smoothstep(skin + 0.02, skin - 0.30, p.y) * (0.85 + 0.3 * cloud(p * 2.3 + 4.0));
	dense += 0.10 * smoothstep(0.03, 0.0, abs(p.y - skin + 0.13)) ;
	// The bones of the pelvis round the socket, with the bright line of its roof.
	vec2 off = p - socket;
	float far = length(off);
	float facing = dot(off / max(far, 0.001), along);
	float round_it = smoothstep(-0.25, 0.25, facing);
	float beyond = smoothstep(head_radius + 0.035, head_radius + 0.075, far);
	dense += pelvis * round_it * beyond * (0.62 - 0.30 * smoothstep(0.35, 1.0, far)) * (0.8 + 0.35 * cloud(p * 6.0));
	dense += pelvis * round_it * 0.62 * exp(-pow((far - head_radius - 0.062) / 0.020, 2.0));
	// The gap in the pelvis below the joint, with its rim.
	vec2 window = (p - socket - vec2(0.50, -0.34)) / vec2(0.23, 0.15);
	float hole = length(window);
	dense += pelvis * (0.42 * exp(-pow((hole - 1.18) / 0.20, 2.0)) - 0.10 * smoothstep(1.0, 0.7, hole));
	// The thigh bone, with the two bumps where its muscles hold.
	float bone = pipe(p, shaft_from, shaft_to, 0.165, 0.150, 0.62) * smoothstep(0.02, 0.30, p.x - shaft_from.x);
	bone = max(bone, (0.70 + 0.16 * cloud(p * 11.0)) * pow(ball(p, shaft_from + vec2(0.085, 0.0), vec2(0.29, 0.182)), 0.75));
	bone = max(bone, 0.46 * ball(p, shaft_from + vec2(0.31, -0.135), vec2(0.11, 0.07)) + 0.2 * step(0.01, ball(p, shaft_from + vec2(0.31, -0.135), vec2(0.11, 0.07))));
	// The neck, up to the break, and the ball with its own bit of neck.
	float closed = 1.0 - smoothstep(0.0, 0.03, gap);
	float line = dot(p - neck_to, along) + jagged(dot(p - neck_to, side));
	float before = line + gap * 0.5 - closed * 0.03;
	float neck = pipe(p, neck_from - along * 0.05, neck_to + along * 0.12, 0.158, 0.132, 0.80);
	bone = max(bone, 0.95 * neck * smoothstep(0.012, -0.012, before));
	vec2 stub_side = vec2(-stub.y, stub.x);
	vec2 broken = head + stub * 0.215;
	float after = dot(p - broken, -stub) - jagged(dot(p - broken, -stub_side)) - gap * 0.35 + closed * 0.03;
	float rest = pipe(p, head, broken + stub * 0.10, 0.175, 0.135, 0.80);
	float grain_lines = 0.06 * sin(dot(p - head, stub_side) * 95.0 + 5.0 * cloud(p * 9.0));
	float globe = ball(p, head, vec2(head_radius));
	float top = max(0.80 * rest, (0.86 + grain_lines) * globe + 0.20 * exp(-pow((length(p - head) - head_radius * 0.965) / 0.014, 2.0))) * smoothstep(-0.012, 0.012, after);
	// Closed, the break is a hair: a line that isn't quite there.
	dense += max(bone, top);
	dense -= closed * 0.30 * exp(-pow(line / 0.0075, 2.0)) * step(abs(dot(p - neck_to, side)), 0.128);
	float light = 1.0 - exp(-max(dense, 0.0) * 1.12);
	light = pow(clamp((light - 0.05) / 0.86, 0.0, 1.0), 1.15);
	// Grain, new twelve times a second.
	float beat = floor(TIME * 12.0);
	light += (hash(floor(spot * 210.0) + beat * 17.0) - 0.5) * 0.075 * (0.4 + light);
	light *= 1.0 - 0.55 * smoothstep(0.80, 1.0, edge);
	light = clamp(light * lit, 0.0, 1.0);
	ALBEDO = mix(vec3(0.020, 0.040, 0.055), vec3(0.88, 0.95, 0.97), light);
}
