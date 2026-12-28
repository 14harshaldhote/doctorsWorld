// Writes down what the iPhone's sums (addons/dw_table/things.cpp) say about
// the pretend desks of tests/ios/things_test.cpp, for ThingsTest.java to
// compare the Android ones with.
//   c++ -std=c++17 -O2 -o say tests/android/things_say.cpp && ./say scenes.bin

#define main other_main
#include "../ios/things_test.cpp"
#undef main

template <typename T>
static void put(FILE *to, const T *from, size_t count) {
	fwrite(from, sizeof(T), count, to);
}

int main(int, char **words) {
	FILE *to = fopen(words[1], "wb");
	struct Turn {
		int what, loose;
		bool flat, afresh;
		float by, and_;
	};
	const Turn turns[] = { { MUG, 120, true, true, 0.21f, 0.4f }, { NOTHING, 120, true, false, 0.21f, 0.4f }, { MUG, 0, true, true, 0.35f, -0.2f },
		{ MUG, 120, false, true, 0.35f, -0.2f }, { MUG, 6, false, true, 0.35f, -0.2f }, { BOOK, 120, true, true, 0.21f, 0.4f },
		{ MUG, 120, true, false, 0.21f, 0.4f }, { JOINED, 120, true, false, 0.21f, 0.4f }, { JOINED, 120, true, true, 0.21f, 0.4f } };
	const int32_t count = sizeof(turns) / sizeof(turns[0]);
	put(to, &count, 1);
	Memory memory;
	for (const Turn &turn : turns) {
		Scene scene;
		build(&scene, turn.what, turn.loose, turn.flat, turn.by, turn.and_);
		memory = turn.afresh ? Memory() : memory;
		const int32_t found = find_things(scene.ask, &memory, scene.marks.data());
		const int32_t head[5] = { WIDE, HIGH, turn.loose, turn.flat, turn.afresh };
		put(to, head, 5);
		put(to, scene.near.data(), scene.near.size());
		put(to, scene.ask.view, 16);
		put(to, scene.ask.lens, 4);
		put(to, scene.points.data(), scene.points.size());
		put(to, &DESK[0][0], 12);
		put(to, &found, 1);
		put(to, scene.marks.data(), scene.marks.size());
	}
	fclose(to);
	return 0;
}
