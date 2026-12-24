// Doctors World table, what stands in front: the sums.
//
// A mug, a laptop or a chair between the phone and the ward has to hide the
// part of the ward behind it. The phone's camera can't measure how far away
// everything is without a LiDAR scanner, but a small network (assets/depth)
// can tell from any picture what is nearer than what. This works out real
// distances from that: the phone knows a few hundred points and the flat
// things in the room exactly, and they say how the network's numbers have to
// be read in this picture. Whatever then stands higher than the table (or the
// floor) the ward stands on is a thing.
//
// Plain C++ without any of Apple's headers, so that tests/ios/things_test.cpp
// runs it on any computer. table_ios.cpp calls it on a thread of its own.

#define DW_THINGS

#include <math.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include <vector>

namespace dw_things {

// One picture and all that is known about the room it was taken in. Places
// are in the room, in metres.
struct Ask {
	const float *near; // How near everything is, on the network's own scale.
	int width;
	int height;
	float view[16]; // From the room to the phone, column by column.
	float lens[4]; // The picture's focal lengths and middle, in its points.
	const float (*point)[3]; // Loose points the phone follows.
	int points;
	const float (*corner)[3]; // The outlines of the flat things, one after another.
	const int *corners; // How many corners each has.
	const int *upright; // 1 for a wall, 0 for a level one.
	int flats;
	float spot[3]; // What the ward stands on: a place on the table or the floor.
	const uint8_t *somebody; // The outline of real people, or null: they have their own (copy_outline).
	int who_width;
	int who_height;
	int who_row;
};

// How the network's numbers are read: 1 / metres = by * number + and_.
struct Reading {
	float by;
	float and_;
	float agree; // How many of the known places agree, 0 to 1.
};

// What is kept from one look to the next: how the numbers were read, and
// what was a thing, so that an edge that is hard to tell doesn't flicker.
struct Memory {
	Reading reading = { 0.0f, 0.0f, 0.0f };
	std::vector<uint8_t> thing; // One byte a point, empty before the first look.
	float view[16];
	float lens[4];
};

static const float NEAREST = 0.15f; // As in table_ios.cpp.
static const float FURTHEST = 12.0f;

// A thing is this much nearer than the table behind it for certain; and as
// far down as this it still belongs to one, a little further where there was
// one a moment ago.
static const float SURE = 0.90f;
static const float STILL = 0.955f;
static const float STILL_THERE = 0.975f;
// What lies flat and is lower than this (metres), a keyboard, a book or the
// lower half of a laptop, is as good as the table: it hides next to nothing,
// and the ward may stand on it.
static const float LOW = 0.04f;
static const int SLOPE = 8; // Points up and down that say whether it is flat.
// The distance goes on for this many points past a thing's edge, for the
// sheet that stands there (InFront).
static const int PAST = 6;

struct Known {
	float number;
	float near; // 1 / metres
	float weight;
};

static uint8_t far_code(float metres) {
	if (!(metres > NEAREST)) {
		return 1;
	}
	return (uint8_t)lrintf(fminf(1.0f + 254.0f * logf(metres / NEAREST) / logf(FURTHEST / NEAREST), 255.0f));
}

struct Ray {
	float from[3];
	float way[3][3]; // The phone's sides in the room: right, up, back.

	explicit Ray(const Ask &ask) {
		const float *v = ask.view;
		for (int row = 0; row < 3; row++) {
			for (int column = 0; column < 3; column++) {
				way[row][column] = v[column * 4 + row];
			}
		}
		for (int axis = 0; axis < 3; axis++) {
			from[axis] = -(way[0][axis] * v[12] + way[1][axis] * v[13] + way[2][axis] * v[14]);
		}
	}

	// Out through a point of the picture, one metre deep.
	void through(const Ask &ask, float x, float y, float out[3]) const {
		float right = (x - ask.lens[2]) / ask.lens[0];
		float up = (ask.lens[3] - y) / ask.lens[1];
		for (int axis = 0; axis < 3; axis++) {
			out[axis] = way[0][axis] * right + way[1][axis] * up - way[2][axis];
		}
	}
};

struct Flat {
	float at[3];
	float normal[3];
	const float (*corner)[3];
	int corners;
	bool wall;
};

static float dotted(const float a[3], const float b[3]) {
	return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
}

// How the outline lies: a point of it and the way it faces.
static bool lie(const float (*corner)[3], int corners, bool wall, Flat *flat) {
	flat->corner = corner;
	flat->corners = corners;
	flat->wall = wall;
	float normal[3] = { 0.0f, 0.0f, 0.0f };
	float middle[3] = { 0.0f, 0.0f, 0.0f };
	for (int index = 0; index < corners; index++) {
		const float *one = corner[index];
		const float *next = corner[(index + 1) % corners];
		normal[0] += (one[1] - next[1]) * (one[2] + next[2]);
		normal[1] += (one[2] - next[2]) * (one[0] + next[0]);
		normal[2] += (one[0] - next[0]) * (one[1] + next[1]);
		for (int axis = 0; axis < 3; axis++) {
			middle[axis] += one[axis] / corners;
		}
	}
	float size = sqrtf(dotted(normal, normal));
	if (!(size > 1e-4f)) {
		return false;
	}
	for (int axis = 0; axis < 3; axis++) {
		flat->normal[axis] = normal[axis] / size;
		flat->at[axis] = middle[axis];
	}
	return true;
}

// How deep a ray meets a flat thing's plane, or 0. within: only inside its
// outline.
static float meets(const Ray &ray, const float way[3], const Flat &flat, bool within) {
	float towards = dotted(way, flat.normal);
	if (fabsf(towards) < 0.02f) {
		return 0.0f;
	}
	float off[3] = { flat.at[0] - ray.from[0], flat.at[1] - ray.from[1], flat.at[2] - ray.from[2] };
	float deep = dotted(off, flat.normal) / towards;
	if (deep < 0.05f || deep > 20.0f || !within) {
		return deep < 0.05f || deep > 20.0f ? 0.0f : deep;
	}
	// Looked at along its largest side, is the place inside the outline?
	int skip = fabsf(flat.normal[0]) > fabsf(flat.normal[1]) ? 0 : 1;
	skip = fabsf(flat.normal[2]) > fabsf(flat.normal[skip]) ? 2 : skip;
	int a = (skip + 1) % 3;
	int b = (skip + 2) % 3;
	float x = ray.from[a] + way[a] * deep;
	float y = ray.from[b] + way[b] * deep;
	bool inside = false;
	for (int index = 0, before = flat.corners - 1; index < flat.corners; before = index++) {
		const float *one = flat.corner[index];
		const float *other = flat.corner[before];
		if ((one[b] > y) != (other[b] > y) && x < (other[a] - one[a]) * (y - one[b]) / (other[b] - one[b]) + one[a]) {
			inside = !inside;
		}
	}
	return inside ? deep : 0.0f;
}

static float agreeing(const std::vector<Known> &known, float by, float and_, float within) {
	float sum = 0.0f;
	for (const Known &one : known) {
		float said = by * one.number + and_;
		sum += fabsf(said - one.near) < within * one.near ? one.weight : 0.0f;
	}
	return sum;
}

// Finds how the numbers have to be read: the line most of the known places
// agree on. The last picture's is tried first.
static bool read_numbers(const std::vector<Known> &known, Reading *reading) {
	float all = 0.0f;
	for (const Known &one : known) {
		all += one.weight;
	}
	if (known.size() < 16 || all < 12.0f) {
		return false;
	}
	float best = 0.0f;
	float by = 0.0f;
	float and_ = 0.0f;
	if (reading->by > 0.0f) {
		best = agreeing(known, reading->by, reading->and_, 0.05f) * 1.02f;
		by = reading->by;
		and_ = reading->and_;
	}
	uint32_t dice = 2463534242u;
	for (int turn = 0; turn < 240; turn++) {
		dice ^= dice << 13;
		dice ^= dice >> 17;
		dice ^= dice << 5;
		const Known &one = known[dice % known.size()];
		const Known &other = known[(dice >> 12) % known.size()];
		if (fabsf(one.number - other.number) < 1e-3f) {
			continue;
		}
		float slope = (one.near - other.near) / (one.number - other.number);
		float rest = one.near - slope * one.number;
		if (!(slope > 1e-4f)) {
			continue;
		}
		float sum = agreeing(known, slope, rest, 0.05f);
		if (sum > best) {
			best = sum;
			by = slope;
			and_ = rest;
		}
	}
	if (!(by > 0.0f)) {
		return false;
	}
	for (int turn = 0; turn < 3; turn++) {
		double n = 0.0, x = 0.0, y = 0.0, xx = 0.0, xy = 0.0;
		for (const Known &one : known) {
			if (fabsf(by * one.number + and_ - one.near) > 0.07f * one.near) {
				continue;
			}
			double weight = one.weight / (one.near * one.near); // Errors are shares of the distance.
			n += weight;
			x += weight * one.number;
			y += weight * one.near;
			xx += weight * one.number * one.number;
			xy += weight * one.number * one.near;
		}
		double under = n * xx - x * x;
		if (!(under > 1e-9 * n * xx)) {
			break;
		}
		double slope = (n * xy - x * y) / under;
		if (!(slope > 1e-4)) {
			break;
		}
		by = (float)slope;
		and_ = (float)((y - slope * x) / n);
	}
	reading->by = by;
	reading->and_ = and_;
	reading->agree = agreeing(known, by, and_, 0.07f) / all;
	return reading->agree > 0.4f;
}

// Solves three equations for three numbers.
static bool solve(double m[3][4], double out[3]) {
	for (int step = 0; step < 3; step++) {
		int most = step;
		for (int row = step + 1; row < 3; row++) {
			most = fabs(m[row][step]) > fabs(m[most][step]) ? row : most;
		}
		if (fabs(m[most][step]) < 1e-9) {
			return false;
		}
		for (int column = 0; column < 4; column++) {
			double kept = m[step][column];
			m[step][column] = m[most][column];
			m[most][column] = kept;
		}
		for (int row = 0; row < 3; row++) {
			if (row != step) {
				double times = m[row][step] / m[step][step];
				for (int column = step; column < 4; column++) {
					m[row][column] -= times * m[step][column];
				}
			}
		}
	}
	for (int row = 0; row < 3; row++) {
		out[row] = m[row][3] / m[row][row];
	}
	return true;
}

// The camera's picture (full range YCbCr, as ARKit hands it over) as small as
// the network wants it, in blue, green, red and one spare byte a point.
// turned: the phone is held the other way up.
static void shrink_picture(const uint8_t *bright, size_t bright_row, const uint8_t *colour, size_t colour_row, int from_width,
		int from_height, bool turned, int width, int height, uint8_t *to, size_t to_row) {
	for (int y = 0; y < height; y++) {
		int from_y = turned ? height - 1 - y : y;
		int top = from_y * from_height / height;
		int bottom = (from_y + 1) * from_height / height;
		for (int x = 0; x < width; x++) {
			int from_x = turned ? width - 1 - x : x;
			int left = from_x * from_width / width;
			int right = (from_x + 1) * from_width / width;
			uint32_t light = 0;
			for (int line = top; line < bottom; line++) {
				const uint8_t *row = bright + (size_t)line * bright_row;
				for (int at = left; at < right; at++) {
					light += row[at];
				}
			}
			uint32_t blue = 0;
			uint32_t red = 0;
			int tints = 0;
			for (int line = top / 2; line <= (bottom - 1) / 2; line++) {
				const uint8_t *row = colour + (size_t)line * colour_row;
				for (int at = left / 2; at <= (right - 1) / 2; at++) {
					blue += row[at * 2];
					red += row[at * 2 + 1];
					tints++;
				}
			}
			float l = (float)light / (float)((right - left) * (bottom - top));
			float b = (float)blue / (float)tints - 128.0f;
			float r = (float)red / (float)tints - 128.0f;
			const float parts[3] = { l + 1.772f * b, l - 0.3441f * b - 0.7141f * r, l + 1.402f * r };
			uint8_t *out = to + (size_t)y * to_row + (size_t)x * 4;
			for (int part = 0; part < 3; part++) {
				out[part] = (uint8_t)(parts[part] < 0.0f ? 0.0f : parts[part] > 255.0f ? 255.0f : parts[part] + 0.5f);
			}
			out[3] = 255;
		}
	}
}

// The network answers in numbers of two bytes.
static float from_half(uint16_t half) {
	uint32_t sign = (uint32_t)(half & 0x8000u) << 16;
	uint32_t power = (half >> 10) & 31u;
	uint32_t rest = half & 1023u;
	if (power == 0) { // Too small to matter.
		return 0.0f;
	}
	uint32_t whole = sign | (power == 31 ? 0x7F800000u : (power + 112u) << 23) | rest << 13;
	float out;
	memcpy(&out, &whole, sizeof(out));
	return out;
}

// The middle of everything within so many points, along the rows and then
// along the columns.
static void smooth(std::vector<float> *values, int width, int height, int reach) {
	std::vector<float> line((size_t)(width > height ? width : height));
	for (int pass = 0; pass < 2; pass++) {
		int lines = pass == 0 ? height : width;
		int length = pass == 0 ? width : height;
		size_t step = pass == 0 ? 1 : (size_t)width;
		for (int one = 0; one < lines; one++) {
			float *first = values->data() + (pass == 0 ? (size_t)one * width : (size_t)one);
			for (int at = 0; at < length; at++) {
				line[at] = first[(size_t)at * step];
			}
			for (int at = 0; at < length; at++) {
				int from = at - reach > 0 ? at - reach : 0;
				int to = at + reach < length - 1 ? at + reach : length - 1;
				float sum = 0.0f;
				for (int other = from; other <= to; other++) {
					sum += line[other];
				}
				first[(size_t)at * step] = sum / (float)(to - from + 1);
			}
		}
	}
}

// Whether that place in the room was part of a thing at the last look.
static bool was_there(const Ask &ask, const Ray &ray, const Memory &memory, int x, int y, float metres) {
	if (memory.thing.size() != (size_t)ask.width * ask.height) {
		return false;
	}
	float way[3];
	ray.through(ask, x + 0.5f, y + 0.5f, way);
	float at[3];
	for (int axis = 0; axis < 3; axis++) {
		at[axis] = ray.from[axis] + way[axis] * metres;
	}
	const float *v = memory.view;
	float deep = -(v[2] * at[0] + v[6] * at[1] + v[10] * at[2] + v[14]);
	if (deep < 0.05f) {
		return false;
	}
	int then_x = (int)(memory.lens[2] + memory.lens[0] * (v[0] * at[0] + v[4] * at[1] + v[8] * at[2] + v[12]) / deep);
	int then_y = (int)(memory.lens[3] - memory.lens[1] * (v[1] * at[0] + v[5] * at[1] + v[9] * at[2] + v[13]) / deep);
	return then_x >= 0 && then_y >= 0 && then_x < ask.width && then_y < ask.height && memory.thing[(size_t)then_y * ask.width + then_x] != 0;
}

// Marks the things in the picture: two bytes a point, 255 for a thing and 0
// for none (in between along its edge), and how far away it is (far_code), a
// little past its edge too.
// Returns how many points are part of one, or -1 when the numbers can't be
// read in this picture.
static int find_things(const Ask &ask, Memory *memory, uint8_t *out) {
	Reading *reading = &memory->reading;
	const int width = ask.width;
	const int height = ask.height;
	const size_t all = (size_t)width * height;
	memset(out, 0, all * 2);
	const Ray ray(ask);
	std::vector<Flat> flats;
	const float(*from)[3] = ask.corner;
	for (int index = 0; index < ask.flats; index++) {
		Flat flat;
		if (ask.corners[index] >= 3 && lie(from, ask.corners[index], ask.upright[index] != 0, &flat)) {
			flats.push_back(flat);
		}
		from += ask.corners[index];
	}
	Flat ground;
	memset(&ground, 0, sizeof(ground));
	memcpy(ground.at, ask.spot, sizeof(ground.at));
	ground.normal[1] = 1.0f;

	// What is known for certain: the loose points, and the flat things on a
	// grid over the picture.
	std::vector<Known> known;
	for (int index = 0; index < ask.points; index++) {
		float off[3] = { ask.point[index][0] - ray.from[0], ask.point[index][1] - ray.from[1], ask.point[index][2] - ray.from[2] };
		float deep = -dotted(off, ray.way[2]);
		if (!(deep > 0.08f && deep < 8.0f)) {
			continue;
		}
		int x = (int)(ask.lens[2] + ask.lens[0] * dotted(off, ray.way[0]) / deep);
		int y = (int)(ask.lens[3] - ask.lens[1] * dotted(off, ray.way[1]) / deep);
		if (x >= 1 && y >= 1 && x < width - 1 && y < height - 1) {
			known.push_back({ ask.near[y * width + x], 1.0f / deep, 1.0f });
		}
	}
	const int apart = 14;
	std::vector<Known> flat_known;
	for (int y = apart / 2; y < height; y += apart) {
		for (int x = apart / 2; x < width; x += apart) {
			float way[3];
			ray.through(ask, x + 0.5f, y + 0.5f, way);
			float nearest = 0.0f;
			for (const Flat &flat : flats) {
				float deep = meets(ray, way, flat, true);
				nearest = deep > 0.0f && (nearest == 0.0f || deep < nearest) ? deep : nearest;
			}
			if (nearest > 0.0f) {
				flat_known.push_back({ ask.near[y * width + x], 1.0f / nearest, 1.0f });
			}
		}
	}
	// The flat things count for as much as the points do, together. When the
	// two say something different, the points are right: the phone keeps the
	// outline of a table long after it has found a better place for it.
	const std::vector<Known> loose = known;
	float share = flat_known.empty() ? 0.0f : fminf(1.0f, fmaxf((float)known.size(), 40.0f) / flat_known.size());
	for (Known &one : flat_known) {
		one.weight = share;
		known.push_back(one);
	}
	const Reading before = *reading;
	bool good = read_numbers(known, reading);
	if (!good || reading->agree < 0.6f) {
		Reading other = before;
		if (read_numbers(loose, &other) && other.agree > (good ? reading->agree : 0.0f) + 0.1f) {
			*reading = other;
			good = true;
		}
	}
	if (!good) {
		*reading = before;
		return -1;
	}

	// How much nearer everything is than the table behind it. The network's
	// table is a little tilted or bent now and then: whatever is almost flat
	// says by how much.
	std::vector<float> metres(all);
	std::vector<float> behind(all);
	double sums[3][4];
	memset(sums, 0, sizeof(sums));
	double flat_points = 0.0;
	for (int y = 0; y < height; y++) {
		for (int x = 0; x < width; x++) {
			size_t at = (size_t)y * width + x;
			float way[3];
			ray.through(ask, x + 0.5f, y + 0.5f, way);
			float deep = way[1] < -0.02f ? (ground.at[1] - ray.from[1]) / way[1] : 0.0f;
			behind[at] = deep > 0.05f && deep < 20.0f ? deep : 20.0f;
			float close = reading->by * ask.near[at] + reading->and_;
			metres[at] = close > 1.0f / FURTHEST ? 1.0f / close : FURTHEST;
			float ratio = metres[at] / behind[at];
			if ((x & 3) == 0 && (y & 3) == 0 && ratio > 0.94f && ratio < 1.07f) {
				double row[3] = { 1.0, (double)x / width - 0.5, (double)y / height - 0.5 };
				for (int one = 0; one < 3; one++) {
					for (int other = 0; other < 3; other++) {
						sums[one][other] += row[one] * row[other];
					}
					sums[one][3] += row[one] * ratio;
				}
				flat_points += 1.0;
			}
		}
	}
	double bent[3] = { 1.0, 0.0, 0.0 };
	if (flat_points > 200.0 && !solve(sums, bent)) {
		bent[0] = 1.0;
		bent[1] = bent[2] = 0.0;
	}

	std::vector<float> high(all); // Over the table.
	for (int y = 0; y < height; y++) {
		for (int x = 0; x < width; x++) {
			size_t at = (size_t)y * width + x;
			double even = bent[0] + bent[1] * ((double)x / width - 0.5) + bent[2] * ((double)y / height - 0.5);
			even = even < 0.92 ? 0.92 : even > 1.08 ? 1.08 : even;
			metres[at] = (float)(metres[at] / even);
			float way[3];
			ray.through(ask, x + 0.5f, y + 0.5f, way);
			high[at] = ray.from[1] + way[1] * metres[at] - ground.at[1];
		}
	}

	// Evened out a little, or a slope would be a matter of luck.
	smooth(&high, width, height, 3);

	// The walls the phone has measured are never in front of anything.
	std::vector<uint8_t> mark(all, 0); // 1 maybe, 2 sure
	for (int y = 0; y < height; y++) {
		for (int x = 0; x < width; x++) {
			size_t at = (size_t)y * width + x;
			if (ask.somebody != nullptr) {
				int who_x = x * ask.who_width / width;
				int who_y = y * ask.who_height / height;
				if (ask.somebody[who_y * ask.who_row + who_x] > 127) {
					continue;
				}
			}
			float ratio = metres[at] / behind[at];
			if (ratio >= STILL_THERE || (ratio >= STILL && !was_there(ask, ray, *memory, x, y, metres[at]))) {
				continue;
			}
			if (high[at] < LOW) {
				float steep = 0.25f * SLOPE * metres[at] / ask.lens[1];
				bool flat_above = y >= SLOPE && fabsf(high[at - (size_t)SLOPE * width] - high[at]) < steep;
				bool flat_below = y + SLOPE < height && fabsf(high[at] - high[at + (size_t)SLOPE * width]) < steep;
				if (flat_above || flat_below) {
					continue;
				}
			}
			bool wall = false;
			for (const Flat &flat : flats) {
				if (flat.wall) {
					float way[3];
					ray.through(ask, x + 0.5f, y + 0.5f, way);
					float deep = meets(ray, way, flat, false);
					wall = wall || (deep > 0.0f && metres[at] > deep * 0.92f);
				}
			}
			if (!wall) {
				mark[at] = ratio < SURE ? 2 : 1;
			}
		}
	}

	// A thing is every "maybe" that hangs together with something sure.
	std::vector<int> queue;
	std::vector<uint8_t> seen(all, 0);
	int points = 0;
	for (size_t start = 0; start < all; start++) {
		if (mark[start] != 2 || seen[start]) {
			continue;
		}
		queue.clear();
		queue.push_back((int)start);
		seen[start] = 1;
		int sure = 0;
		int along_top = 0;
		for (size_t next = 0; next < queue.size(); next++) {
			int at = queue[next];
			int x = at % width;
			int y = at / width;
			sure += mark[at] == 2;
			along_top += y == 0;
			const int beside[4] = { x > 0 ? at - 1 : -1, x + 1 < width ? at + 1 : -1, y > 0 ? at - width : -1, y + 1 < height ? at + width : -1 };
			for (int other : beside) {
				if (other < 0 || seen[other] || mark[other] == 0) {
					continue;
				}
				// Not from one thing into another one far behind it.
				if (fabsf(metres[other] - metres[at]) > 0.08f * metres[at]) {
					continue;
				}
				seen[other] = 1;
				queue.push_back(other);
			}
		}
		// Crumbs are mistakes, and what fills the picture or most of its top
		// edge is a wall or a cupboard: the ward would be gone behind it.
		bool huge = queue.size() > all * 0.45 || along_top > width * 0.8f;
		if (sure < 60) {
			continue;
		}
		for (int at : queue) {
			// A mug that seems to hang together with the wall for a moment
			// is still a mug.
			if (huge && !was_there(ask, ray, *memory, at % width, at / width, metres[at])) {
				continue;
			}
			out[(size_t)at * 2] = 255;
			out[(size_t)at * 2 + 1] = far_code(metres[at]);
			points++;
		}
	}
	memory->thing.resize(all);
	for (size_t at = 0; at < all; at++) {
		memory->thing[at] = out[at * 2];
	}
	memcpy(memory->view, ask.view, sizeof(memory->view));
	memcpy(memory->lens, ask.lens, sizeof(memory->lens));
	if (points == 0) {
		return 0;
	}

	// The nearest distance goes on past the edges, to the sides and then up
	// and down.
	std::vector<uint8_t> line((size_t)(width > height ? width : height));
	for (int pass = 0; pass < 2; pass++) {
		int lines = pass == 0 ? height : width;
		int length = pass == 0 ? width : height;
		int step = pass == 0 ? 1 : width;
		for (int one = 0; one < lines; one++) {
			uint8_t *first = out + (size_t)(pass == 0 ? one * width : one) * 2 + 1;
			for (int at = 0; at < length; at++) {
				line[at] = first[(size_t)at * step * 2];
			}
			for (int at = 0; at < length; at++) {
				int nearest = 256;
				int until = at + PAST < length - 1 ? at + PAST : length - 1;
				if (line[at] != 0 && first[(size_t)at * step * 2 - 1] != 0) {
					continue;
				}
				for (int other = at > PAST ? at - PAST : 0; other <= until; other++) {
					nearest = line[other] != 0 && line[other] < nearest ? line[other] : nearest;
				}
				first[(size_t)at * step * 2] = nearest < 256 ? (uint8_t)nearest : 0;
			}
		}
	}

	// A soft edge, or the sheet would show the points of so small a picture.
	std::vector<uint8_t> soft(line.size());
	for (int pass = 0; pass < 2; pass++) {
		int lines = pass == 0 ? height : width;
		int length = pass == 0 ? width : height;
		size_t step = (pass == 0 ? 1 : (size_t)width) * 2;
		for (int one = 0; one < lines; one++) {
			uint8_t *first = out + (size_t)(pass == 0 ? one * width : one) * 2;
			for (int at = 0; at < length; at++) {
				soft[at] = first[at * step];
			}
			for (int at = 0; at < length; at++) {
				int before = soft[at > 0 ? at - 1 : 0];
				int after = soft[at + 1 < length ? at + 1 : length - 1];
				first[at * step] = (uint8_t)((before + 2 * soft[at] + after + 2) / 4);
			}
		}
	}
	return points;
}

} // namespace dw_things
