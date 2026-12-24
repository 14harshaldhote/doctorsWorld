// What stands in front of the ward (addons/dw_table/things.cpp), on a pretend
// desk with a mug on it. Runs on any computer:
//   c++ -std=c++17 -O2 tests/ios/things_test.cpp -o things_test && ./things_test

#include "../../addons/dw_table/things.cpp"

#include <stdio.h>

using namespace dw_things;

static int wrong = 0;

static void expect(bool good, const char *what, double got = 0.0, double wanted = 0.0) {
	printf("%s %s", good ? "  ok  " : "WRONG ", what);
	if (!good) {
		wrong++;
		printf(" (got %f, wanted %f)", got, wanted);
	}
	printf("\n");
}

static const int WIDE = 518;
static const int HIGH = 392;
static const float LENS[4] = { 401.0f, 401.0f, 259.0f, 196.0f };
// The phone is 42 cm over the desk and looks 45 degrees down.
static const float EYE[3] = { 0.0f, 0.42f, 0.42f };
static const float TILT = 0.7854f;
// What stands there: nothing, a mug, a thick book, or a mug with a cupboard
// right behind it that the network can't tell from it.
enum { NOTHING, MUG, BOOK, JOINED };
static const float BOX_LOW[4][3] = { { 0, 0, 0 }, { -0.045f, 0.0f, 0.06f }, { -0.15f, 0.0f, -0.05f }, { -0.045f, 0.0f, 0.06f } };
static const float BOX_HIGH[4][3] = { { 0, 0, 0 }, { 0.045f, 0.1f, 0.15f }, { 0.15f, 0.03f, 0.17f }, { 0.045f, 0.1f, 0.15f } };
static const float WALL = -0.5f; // Behind the desk.

struct Scene {
	std::vector<float> near;
	std::vector<float> points;
	std::vector<uint8_t> marks;
	Ask ask;
};

static void way_of(int x, int y, float way[3]) {
	float right = ((float)x + 0.5f - LENS[2]) / LENS[0];
	float up = (LENS[3] - (float)y - 0.5f) / LENS[1];
	way[0] = right;
	way[1] = up * cosf(TILT) - sinf(TILT);
	way[2] = -up * sinf(TILT) - cosf(TILT);
}

// How deep the pretend room is there. Because of how "way" is made, the
// distance along it is the depth in front of the phone.
static float deep(int x, int y, int what) {
	float way[3];
	way_of(x, y, way);
	float best = way[1] < 0.0f ? -EYE[1] / way[1] : 1e9f;
	if (way[2] < 0.0f) {
		best = fminf(best, (WALL - EYE[2]) / way[2]);
	}
	if (what == JOINED && (y < 60 || (x > 250 && x < 268 && y < 200))) {
		best = fminf(best, 0.46f);
	}
	if (what != NOTHING) {
		float in = 0.0f, out = 1e9f;
		for (int axis = 0; axis < 3; axis++) {
			float one = (BOX_LOW[what][axis] - EYE[axis]) / (way[axis] == 0.0f ? 1e-9f : way[axis]);
			float two = (BOX_HIGH[what][axis] - EYE[axis]) / (way[axis] == 0.0f ? 1e-9f : way[axis]);
			in = fmaxf(in, fminf(one, two));
			out = fminf(out, fmaxf(one, two));
		}
		if (in < out) {
			best = fminf(best, in);
		}
	}
	return best;
}

static const float DESK[4][3] = { { -0.8f, 0, 0.6f }, { 0.8f, 0, 0.6f }, { 0.8f, 0, -0.5f }, { -0.8f, 0, -0.5f } };
static const int CORNERS[1] = { 4 };
static const int UPRIGHT[1] = { 0 };

// The network never says metres: its numbers are stretched and shifted, a
// little noisy, and lean to one side.
static void build(Scene *scene, int what, int loose, bool flat, float by, float and_) {
	srand(7);
	scene->near.resize((size_t)WIDE * HIGH);
	scene->marks.assign((size_t)WIDE * HIGH * 2, 7);
	for (int y = 0; y < HIGH; y++) {
		for (int x = 0; x < WIDE; x++) {
			float noise = 1.0f + 0.01f * ((float)(rand() % 200) / 100.0f - 1.0f) + 0.02f * (float)x / (float)WIDE;
			scene->near[(size_t)y * WIDE + x] = (1.0f / deep(x, y, what) * noise - and_) / by;
		}
	}
	scene->points.clear();
	for (int index = 0; index < loose; index++) {
		int x = 20 + rand() % (WIDE - 40), y = 20 + rand() % (HIGH - 40);
		float far = deep(x, y, what), way[3];
		way_of(x, y, way);
		for (int axis = 0; axis < 3; axis++) {
			scene->points.push_back(EYE[axis] + way[axis] * far * (index % 9 == 0 ? 1.4f : 1.0f)); // Some are just wrong.
		}
	}
	Ask &ask = scene->ask;
	memset(&ask, 0, sizeof(ask));
	ask.near = scene->near.data();
	ask.width = WIDE;
	ask.height = HIGH;
	float c = cosf(TILT), s = sinf(TILT);
	const float side[3][3] = { { 1, 0, 0 }, { 0, c, -s }, { 0, s, c } }; // Right, up and back, in the room.
	for (int row = 0; row < 3; row++) {
		float moved = 0.0f;
		for (int axis = 0; axis < 3; axis++) {
			ask.view[axis * 4 + row] = side[row][axis];
			moved -= side[row][axis] * EYE[axis];
		}
		ask.view[12 + row] = moved;
	}
	ask.view[15] = 1.0f;
	memcpy(ask.lens, LENS, sizeof(LENS));
	ask.point = (const float(*)[3])scene->points.data();
	ask.points = loose;
	ask.corner = DESK;
	ask.corners = CORNERS;
	ask.upright = UPRIGHT;
	ask.flats = flat ? 1 : 0;
}

// Where a place in the room is in the picture.
static size_t at(float px, float py, float pz) {
	float y = py - EYE[1], z = pz - EYE[2];
	float up = y * cosf(TILT) - z * sinf(TILT), back = y * sinf(TILT) + z * cosf(TILT);
	int column = (int)(LENS[2] + px / -back * LENS[0]), row = (int)(LENS[3] - up / -back * LENS[1]);
	return ((size_t)row * WIDE + (size_t)column) * 2;
}

static double metres(uint8_t code) {
	return 0.15 * exp((code - 1) / 254.0 * log(12.0 / 0.15));
}

int main() {
	const size_t mug = at(0.0f, 0.05f, 0.15f), rim = at(0.03f, 0.1f, 0.1f), table = at(0.25f, 0.0f, 0.1f), wall = at(0.0f, 0.04f, WALL);
	Scene scene;
	Memory memory;
	const Reading &reading = memory.reading;
	build(&scene, MUG, 120, true, 0.21f, 0.4f);
	int found = find_things(scene.ask, &memory, scene.marks.data());
	expect(found > 3000 && found < 40000, "a mug on the desk is found", found, 12000);
	expect(reading.agree > 0.7f, "most of what the phone knows agrees", reading.agree, 0.8);
	expect(fabsf(reading.by - 0.21f) < 0.015f, "how the numbers are read", reading.by, 0.21);
	expect(scene.marks[mug] == 255 && scene.marks[rim] == 255, "all of it, up to the rim");
	expect(fabs(metres(scene.marks[mug + 1]) - deep((int)(mug / 2 % WIDE), (int)(mug / 2 / WIDE), MUG)) < 0.03, "as far away as it stands",
			metres(scene.marks[mug + 1]), deep((int)(mug / 2 % WIDE), (int)(mug / 2 / WIDE), MUG));
	expect(scene.marks[table] == 0 && scene.marks[table + 1] == 0, "the desk isn't a thing");
	expect(scene.marks[wall] == 0, "nor is the wall behind it");
	int left = (int)(mug / 2 % WIDE), row = (int)(mug / 2 / WIDE);
	while (left > 0 && scene.marks[((size_t)row * WIDE + left) * 2] > 0) {
		left--;
	}
	expect(scene.marks[((size_t)row * WIDE + left - 1) * 2 + 1] > 0, "how far it is goes on past its edge");

	build(&scene, NOTHING, 120, true, 0.21f, 0.4f);
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(found == 0, "an empty desk is empty", found, 0);

	memory = Memory();
	build(&scene, MUG, 0, true, 0.35f, -0.2f);
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(found > 3000 && scene.marks[mug] == 255, "the desk's outline alone is enough", found, 12000);
	memory = Memory();
	build(&scene, MUG, 120, false, 0.35f, -0.2f);
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(found > 3000 && scene.marks[mug] == 255, "and so are loose points alone", found, 12000);
	memory = Memory();
	build(&scene, MUG, 6, false, 0.35f, -0.2f);
	expect(find_things(scene.ask, &memory, scene.marks.data()) == -1, "a few points aren't: no guesses");

	// A book on the desk hides next to nothing, and the ward may stand on it.
	memory = Memory();
	build(&scene, BOOK, 120, true, 0.21f, 0.4f);
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(scene.marks[at(0.0f, 0.03f, 0.06f)] == 0 && found < 6000, "what lies flat isn't in front of anything", found, 0);
	// For a moment the mug seems to be one with a cupboard behind it.
	build(&scene, MUG, 120, true, 0.21f, 0.4f);
	find_things(scene.ask, &memory, scene.marks.data());
	build(&scene, JOINED, 120, true, 0.21f, 0.4f);
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(scene.marks[mug] == 255 && found < 40000, "a mug that was there still is", found, 12000);
	expect(scene.marks[(20 * WIDE + 100) * 2] == 0, "and the cupboard isn't");
	memory = Memory();
	expect(find_things(scene.ask, &memory, scene.marks.data()) == 0, "seen like that at first sight, it is left out");

	std::vector<uint8_t> who(256 * 192, 255);
	build(&scene, MUG, 120, true, 0.21f, 0.4f);
	scene.ask.somebody = who.data();
	scene.ask.who_width = 256;
	scene.ask.who_height = 192;
	scene.ask.who_row = 256;
	found = find_things(scene.ask, &memory, scene.marks.data());
	expect(found == 0, "real people have their own outline", found, 0);

	// A picture four by four, brighter to the right, red on the left.
	const uint8_t bright[16] = { 0, 80, 160, 240, 0, 80, 160, 240, 0, 80, 160, 240, 0, 80, 160, 240 };
	const uint8_t colour[8] = { 128, 228, 128, 128, 128, 228, 128, 128 };
	uint8_t small[4 * 4 * 4], other[4 * 4 * 4];
	shrink_picture(bright, 4, colour, 4, 4, 4, false, 4, 4, small, 16);
	shrink_picture(bright, 4, colour, 4, 4, 4, true, 4, 4, other, 16);
	expect(small[3 * 4] > 200 && small[3 * 4 + 2] > 200, "bright is bright", small[3 * 4], 240);
	expect(small[2] > small[0] + 50, "red is red", small[2], 140);
	expect(memcmp(small, other + 15 * 4, 3) == 0, "held the other way up, it is turned round");
	expect(from_half(0x3C00) == 1.0f && from_half(0xC000) == -2.0f && from_half(0) == 0.0f && fabsf(from_half(0x3555) - 0.33325f) < 1e-4f, "short numbers");
	printf("%s\n", wrong == 0 ? "All good." : "Something is wrong.");
	return wrong == 0 ? 0 : 1;
}
