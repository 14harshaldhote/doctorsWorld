// Doctors World table, iOS side: "Ward 4 on your table".
//
// Added to the exported Xcode project's generated C++ file by
// addons/dw_table/export_plugin.gd. While the game asks for it, this runs
// the phone's own table finder (ARKit) and hands the game each camera
// picture with the phone's place in the room. Nothing is kept or sent
// anywhere: every picture is written over the last one in a single
// temporary file, and the file is deleted when the model goes away.
//
// The game and this code share three environment variables (see TableLink in
// game/core/table_link.gd). The game sets and reads them on the main thread,
// where this code does too. Only the picture itself is copied on a thread of
// its own, because the main thread also draws the game. The file has room
// for two pictures: the game reads the one that is finished while the next
// is written into the other, so a picture is never half written when the
// game reads it.
//
//   DW_TABLE        written by the game, read here four times a second:
//                     DW1 look WIDTH HEIGHT SCALE X Y Z FILE   (find a table)
//                     DW1 on WIDTH HEIGHT SCALE X Y Z FILE     (found: hold it)
//                     DW1 off
//                   WIDTH and HEIGHT are the screen's, in pixels. SCALE is 1
//                   for whole pictures, 2 for half of them each way, 3 for
//                   half of them, 30 a second, and no more measuring once
//                   the model is down (a hot or an old phone). X, Y and
//                   Z are where the model was put down, in millimetres: the
//                   phone keeps hold of that spot from then on, because it
//                   goes on correcting its idea of the room, and of how high
//                   the floor is, while somebody walks about.
//   DW_TABLE_STATE  written here: "unsupported", "off", "asking", "denied",
//                   "looking" or "seeing".
//   DW_TABLE_FRAME  written here: the number of the last picture, ten digits.
//
// It is plain C++ (the generated file is not Objective-C), so it talks to
// ARKit through the Objective-C runtime.

#include <CoreFoundation/CoreFoundation.h>
#include <CoreGraphics/CoreGraphics.h>
#include <CoreVideo/CoreVideo.h>
#include <dispatch/dispatch.h>
#include <dlfcn.h>
#include <fcntl.h>
#include <math.h>
#include <objc/message.h>
#include <objc/objc.h>
#include <objc/runtime.h>
#include <simd/simd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <time.h>
#include <unistd.h>
#if defined(__ARM_NEON)
#include <arm_neon.h>
#endif

#include <string>
#include <vector>

// In the exported project both files are one (export_plugin.gd).
#ifndef DW_THINGS
#include "things.cpp"
#endif

namespace dw_table {

// What the file starts with, before the room and the two pictures: each one's
// brightness (one byte a point) and then its colour (two bytes a point).
// TableLink reads the same.
struct Header {
	uint32_t magic; // 0: "DWT1"
	uint32_t number; // 4
	uint32_t bright_width; // 8
	uint32_t bright_height; // 12
	uint32_t colour_width; // 16
	uint32_t colour_height; // 20
	uint32_t tracking; // 24: 0 not at all, 1 unsure, 2 sure
	uint32_t found; // 28: the middle of the screen is on a table: 1 a guess, 2 measured
	float view[16]; // 32: from the room to the phone, column by column
	float lens[16]; // 96: the projection for this screen
	float crop[6]; // 160: from the picture to the screen
	float spot[3]; // 184: the place on the table, or where the held spot is now
	float turn; // 196: how far the held spot has turned since it was put down
	float floor; // 200: how high the measured table or floor is there now
	uint32_t known; // 204: 1 the held spot is followed, 2 its height is measured, 3 both
	uint32_t slot; // 208: which of the two pictures this is about
	float sight; // 212: how bright the picture is, 0 to 1
	float spread; // 216: and how different its points are from each other
	uint32_t near_width; // 220: the outline of real people, 0 when there is none
	uint32_t near_height; // 224
	uint32_t near_room; // 228: the bytes kept for it behind each picture
	uint32_t front; // 232: goes up with every new look at what stands in front
	uint32_t front_after; // 236: how many pictures come before it in the file
	float spare[2]; // 240
	float brightness; // 248: about 1000 in an ordinary room
	float warmth; // 252: the light's colour temperature
};
static_assert(sizeof(Header) == 256, "the game reads this many bytes");

// What the phone knows about the room, after the header and before the
// picture (RoomMap and RoomPeople in the game use it): the flat things it
// has measured, the loose points it follows on everything else, and any
// people, cats and dogs in the picture. None of it needs a LiDAR scanner.
static const long FLATS = 24;
static const long EDGE = 12;
static const long POINTS = 400;
static const long SEEN = 8;

struct Flat {
	uint32_t kind; // 1 level, 2 upright
	uint32_t count;
	float edge[EDGE][3]; // Its outline, in the room.
};

struct Somebody {
	uint32_t kind; // 1 a person, 2 a cat, 3 a dog
	float sure;
	float left; // On the screen, as shares of it, from the top left.
	float top;
	float width;
	float height;
};

struct Room {
	uint32_t number; // 0: goes up whenever the flats and points are new
	uint32_t flats; // 4
	uint32_t points; // 8
	uint32_t seen; // 12
	uint32_t looked; // 16: goes up whenever somebody was looked for
	float battery; // 20: 0 to 1, below 0 when not known
	uint32_t heat; // 24: 0 fine to 3 far too hot
	uint32_t spare; // 28
	float seen_from[16]; // 32: "view" when that picture was taken
	Somebody somebody[SEEN]; // 96
	Flat flat[FLATS]; // 288
	float point[POINTS][3]; // 3936
	uint32_t point_number[POINTS]; // 8736
};
static_assert(sizeof(Room) == 10336, "the game reads this many bytes");
static const size_t BEFORE_PICTURE = sizeof(Header) + sizeof(Room);

// Behind each picture: the outline of the people in it, the player's own hand
// too, as the phone's own finder draws it (1.40.0). Two bytes a point, 255 or 0
// for somebody or nobody, and how far away (far_code). Every iPhone and iPad
// the game runs on can do this without a LiDAR scanner.
static const size_t NEAR_WIDTH = 256;
static const size_t NEAR_HEIGHT = 192;
static const size_t NEAR_ROOM = NEAR_WIDTH * NEAR_HEIGHT * 2;
static const float NEAREST = 0.15f; // metres
static const float FURTHEST = 12.0f;
static const unsigned long WITH_OUTLINES = 3UL; // ARFrameSemanticPersonSegmentationWithDepth

// Behind both pictures: the things in the room, a mug or a chair, that can
// stand in front of the ward (1.44.0). A small network says a few times a
// second what is how near (assets for it: addons/dw_table/depth), things.cpp
// what that makes a thing. They come with where the phone was then. Two bytes
// a point, as for people.
struct Front {
	uint32_t number; // 0
	uint32_t width; // 4
	uint32_t height; // 8
	uint32_t points; // 12: how many of its points are part of a thing
	float lens[4]; // 16: that picture's focal lengths and middle, in its points
	float view[16]; // 32: from the room to the phone
};
static_assert(sizeof(Front) == 96, "the game reads this many bytes");
static const int THINGS_WIDTH = 518;
static const int THINGS_HEIGHT = 392;
static const size_t MARKS = (size_t)THINGS_WIDTH * THINGS_HEIGHT * 2;
static const size_t FRONT_ROOM = sizeof(Front) + MARKS;

static const uint32_t MAGIC = 0x31545744;

static std::string last_order;
static bool wanted = false;
static bool finding = false;
static bool asking = false;
static double screen_width = 0.0;
static double screen_height = 0.0;
static size_t shrink = 1;
static bool easy = false; // 30 pictures a second, and nothing measured that can be left out.
static std::string path;

// The spot the model stands on, once it has been put down.
static simd_float3 put_at = { 0.0f, 0.0f, 0.0f };
static id held = nullptr; // The phone's own mark there (an ARAnchor).
static float height = 0.0f; // The last measured height there.
static bool height_known = false;
static unsigned int since_measured = 0;
static bool watching_planes = false;
static bool outlining = false;

static Room room; // The newest of everything, copied over with each picture.
static unsigned int since_room = 0;
static unsigned int since_phone = 0;
static dispatch_queue_t finder = nullptr;
static bool finding_people = false;
static double next_find = 0.0;
static unsigned int finds = 0;
static uint32_t round_of_finding = 0;

// The network, and when it looks. All of it on a thread of its own, on the
// part of the chip that is made for this: the game never waits for it.
static dispatch_queue_t thinker = nullptr;
static id brain = nullptr;
static bool thinking = false;
static int brain_state = 0; // 0 asleep, 1 awake, -1 this phone can't
static double next_thought = 0.0;
static double last_thought = 0.0;
static uint32_t fronts = 0;
static simd_float4x4 thought_from = matrix_identity_float4x4;
static dw_things::Reading reading = { 0.0f, 0.0f, 0.0f };

static dispatch_source_t slow_timer = nullptr;
static dispatch_source_t fast_timer = nullptr;
static id session = nullptr;
// How long the camera keeps the room after "off" (seconds), and until when.
static const double KEEP_FOR = 3.0;
static double ends_at = 0.0;

static double seconds() {
	struct timespec now;
	clock_gettime(CLOCK_MONOTONIC, &now);
	return (double)now.tv_sec + (double)now.tv_nsec / 1e9;
}
static double last_time = -1.0;
static double handed_time = -1.0;
static uint32_t number = 0;

// Copies the pictures. One at a time, into the half of the file that the
// game isn't reading.
static dispatch_queue_t copier = nullptr;
static bool copying = false;
static uint32_t slot = 0;
static id picture_kind = nullptr; // The camera's own size and speed (an ARVideoFormat).

static int file = -1;
static uint8_t *shared = nullptr;
static size_t shared_size = 0;

static id class_named(const char *name) {
	return (id)objc_getClass(name);
}

static SEL selector(const char *name) {
	return sel_registerName(name);
}

// A big answer (a place, a lens, a box) is handed over differently on an
// Intel processor. No iPhone has one, but a simulator on an old Mac does, and
// so do the Macs that run this file's test.
#if defined(__x86_64__)
#define BIG_ANSWER objc_msgSend_stret
#else
#define BIG_ANSWER objc_msgSend
#endif

static id message(id target, const char *name) {
	return ((id(*)(id, SEL))objc_msgSend)(target, selector(name));
}

static long message_long(id target, const char *name) {
	return ((long (*)(id, SEL))objc_msgSend)(target, selector(name));
}

static double message_double(id target, const char *name) {
	return ((double (*)(id, SEL))objc_msgSend)(target, selector(name));
}

static bool responds(id target, const char *name) {
	return target != nullptr && ((BOOL(*)(id, SEL, SEL))objc_msgSend)(target, selector("respondsToSelector:"), selector(name));
}

static void set_state(const char *value) {
	const char *now = getenv("DW_TABLE_STATE");
	if (now == nullptr || strcmp(now, value) != 0) {
		setenv("DW_TABLE_STATE", value, 1);
	}
}

static bool supported() {
	id kind = class_named("ARWorldTrackingConfiguration");
	if (kind == nullptr) {
		// Linked with the app, but if a build tool ever leaves it out, it is
		// on the phone all the same.
		dlopen("/System/Library/Frameworks/ARKit.framework/ARKit", RTLD_LAZY);
		kind = class_named("ARWorldTrackingConfiguration");
	}
	return kind != nullptr && ((BOOL(*)(id, SEL))objc_msgSend)(kind, selector("isSupported"));
}

// Which way up the game is on the screen (UIInterfaceOrientation).
static long orientation() {
	id app = message(class_named("UIApplication"), "sharedApplication");
	if (responds(app, "connectedScenes")) {
		id scenes = message(message(app, "connectedScenes"), "allObjects");
		long count = message_long(scenes, "count");
		for (long index = 0; index < count; index++) {
			id scene = ((id(*)(id, SEL, unsigned long))objc_msgSend)(scenes, selector("objectAtIndex:"), (unsigned long)index);
			if (responds(scene, "interfaceOrientation")) {
				long way = message_long(scene, "interfaceOrientation");
				if (way >= 1 && way <= 4) {
					return way;
				}
			}
		}
	}
	return 3; // Landscape, home button on the right.
}

// --- The shared file ---------------------------------------------------------

static void close_file() {
	if (copier != nullptr) {
		// Nobody may be writing in it any more.
		dispatch_sync(copier, ^{
		});
	}
	if (shared != nullptr) {
		munmap(shared, shared_size);
		shared = nullptr;
		shared_size = 0;
	}
	if (file >= 0) {
		close(file);
		file = -1;
		unlink(path.c_str());
	}
}

static bool open_file(size_t size) {
	if (shared != nullptr && shared_size == size) {
		return true;
	}
	close_file();
	file = open(path.c_str(), O_RDWR | O_CREAT | O_TRUNC, 0600);
	if (file < 0) {
		return false;
	}
	if (ftruncate(file, (off_t)size) != 0) {
		close_file();
		return false;
	}
	void *memory = mmap(nullptr, size, PROT_READ | PROT_WRITE, MAP_SHARED, file, 0);
	if (memory == MAP_FAILED) {
		close_file();
		return false;
	}
	shared = (uint8_t *)memory;
	shared_size = size;
	return true;
}

// Two rows of the picture become one of half the length: every four points
// their average. "parts" is how many bytes a point has. An iPhone does 16
// points at once; one by one, this alone took half of an iPhone SE's time.
static void halve_rows(const uint8_t *line, const uint8_t *below, size_t parts, size_t width, uint8_t *out) {
	size_t x = 0;
#if defined(__ARM_NEON)
	if (parts == 1) {
		for (; x + 16 <= width; x += 16) {
			uint16x8_t one = vpadalq_u8(vpaddlq_u8(vld1q_u8(line + x * 2)), vld1q_u8(below + x * 2));
			uint16x8_t two = vpadalq_u8(vpaddlq_u8(vld1q_u8(line + x * 2 + 16)), vld1q_u8(below + x * 2 + 16));
			vst1q_u8(out + x, vcombine_u8(vrshrn_n_u16(one, 2), vrshrn_n_u16(two, 2)));
		}
	} else if (parts == 2) {
		for (; x + 8 <= width; x += 8) {
			uint8x16x2_t top = vld2q_u8(line + x * 4);
			uint8x16x2_t bottom = vld2q_u8(below + x * 4);
			uint8x8x2_t both;
			both.val[0] = vrshrn_n_u16(vpadalq_u8(vpaddlq_u8(top.val[0]), bottom.val[0]), 2);
			both.val[1] = vrshrn_n_u16(vpadalq_u8(vpaddlq_u8(top.val[1]), bottom.val[1]), 2);
			vst2_u8(out + x * 2, both);
		}
	}
#endif
	for (; x < width; x++) {
		for (size_t part = 0; part < parts; part++) {
			size_t at = x * 2 * parts + part;
			out[x * parts + part] = (uint8_t)((line[at] + line[at + parts] + below[at] + below[at + parts] + 2) >> 2);
		}
	}
}

// Copies one layer of the picture, without the padding at the end of each
// row. With step 2 every four points become one.
static void copy_layer(CVPixelBufferRef picture, size_t layer, size_t parts, size_t step, size_t width, size_t height,
		uint8_t *to) {
	const uint8_t *from = (const uint8_t *)CVPixelBufferGetBaseAddressOfPlane(picture, layer);
	size_t row = CVPixelBufferGetBytesPerRowOfPlane(picture, layer);
	for (size_t y = 0; y < height; y++) {
		const uint8_t *line = from + y * step * row;
		uint8_t *out = to + y * width * parts;
		if (step == 1) {
			memcpy(out, line, width * parts);
		} else {
			halve_rows(line, line + row, parts, width, out);
		}
	}
}

// A distance as one byte, finer the nearer it is: about 2% a step.
static uint8_t far_code(float metres) {
	if (!(metres > NEAREST)) {
		return 1;
	}
	return (uint8_t)lrintf(fminf(1.0f + 254.0f * logf(metres / NEAREST) / logf(FURTHEST / NEAREST), 255.0f));
}

static bool fits(CVPixelBufferRef layer) {
	return layer != nullptr && CVPixelBufferGetWidth(layer) <= NEAR_WIDTH && CVPixelBufferGetHeight(layer) <= NEAR_HEIGHT;
}

// Puts who is there and how far away side by side. The distance goes on one
// point past the outline, so that the game can smooth its edge. Returns
// false when nobody is there.
static bool copy_outline(CVPixelBufferRef who, CVPixelBufferRef how_far, size_t width, size_t height, uint8_t *to) {
	const uint8_t *somebody = (const uint8_t *)CVPixelBufferGetBaseAddress(who);
	const uint8_t *distance = (const uint8_t *)CVPixelBufferGetBaseAddress(how_far);
	size_t row = CVPixelBufferGetBytesPerRow(who);
	size_t far_row = CVPixelBufferGetBytesPerRow(how_far);
	if (somebody == nullptr || distance == nullptr) {
		return false;
	}
	size_t points = 0;
	for (size_t y = 0; y < height; y++) {
		const uint8_t *line = somebody + y * row;
		const float *far_line = (const float *)(distance + y * far_row);
		uint8_t *out = to + y * width * 2;
		for (size_t x = 0; x < width; x++) {
			bool there = line[x] > 127;
			out[x * 2] = there ? 255 : 0;
			out[x * 2 + 1] = there ? far_code(far_line[x]) : 0;
			points += there;
		}
	}
	if (points == 0) {
		return false;
	}
	for (int pass = 0; pass < 2; pass++) { // To the sides, then up and down.
		size_t step = pass == 0 ? 2 : width * 2;
		for (size_t y = 0; y < height; y++) {
			for (size_t x = 0; x < width; x++) {
				uint8_t *one = to + (y * width + x) * 2;
				if (one[1] != 0) {
					continue;
				}
				// Only from points that had one before this pass (bit 0 of
				// "nobody" marks the new ones until it is over).
				bool before = pass == 0 ? x > 0 : y > 0;
				bool after = pass == 0 ? x + 1 < width : y + 1 < height;
				if (before && (one - step)[1] != 0 && (one - step)[0] != 1) {
					one[1] = (one - step)[1];
					one[0] = 1;
				} else if (after && (one + step)[1] != 0 && (one + step)[0] != 1) {
					one[1] = (one + step)[1];
					one[0] = 1;
				}
			}
		}
		for (size_t index = 0; index < width * height; index++) {
			to[index * 2] = to[index * 2] == 255 ? 255 : 0;
		}
	}
	return true;
}

// How bright a picture is and how much there is to see in it, from a few
// thousand of its points. A finger over the camera leaves neither.
static void look_at_light(const uint8_t *bright, size_t width, size_t height, Header *header) {
	double all = 0.0;
	double squares = 0.0;
	size_t count = 0;
	for (size_t y = 8; y < height; y += 16) {
		for (size_t x = 8; x < width; x += 16) {
			double one = bright[y * width + x] / 255.0;
			all += one;
			squares += one * one;
			count++;
		}
	}
	if (count > 0) {
		header->sight = (float)(all / count);
		header->spread = (float)sqrt(fmax(0.0, squares / count - (all / count) * (all / count)));
	}
}

// --- One picture ---------------------------------------------------------------

static id object_at(id list, long index) {
	return ((id(*)(id, SEL, unsigned long))objc_msgSend)(list, selector("objectAtIndex:"), (unsigned long)index);
}

static simd_float4x4 place_of(id thing, const char *name) {
	return ((simd_float4x4(*)(id, SEL))BIG_ANSWER)(thing, selector(name));
}

// The table under the middle of the screen: one the phone has already
// measured if there is one (2), or its best guess (1). 0 for neither.
static uint32_t find_spot(id frame, simd_float4x4 *spot) {
	if (!responds(frame, "raycastQueryFromPoint:allowingTarget:alignment:")) {
		return 0;
	}
	CGPoint middle = CGPointMake(0.5, 0.5);
	const long targets[2] = { 0, 2 }; // existing plane geometry, estimated plane
	for (int index = 0; index < 2; index++) {
		id query = ((id(*)(id, SEL, CGPoint, long, long))objc_msgSend)(frame,
				selector("raycastQueryFromPoint:allowingTarget:alignment:"), middle, targets[index], 0L);
		if (query == nullptr) {
			continue;
		}
		id results = ((id(*)(id, SEL, id))objc_msgSend)(session, selector("raycast:"), query);
		if (results != nullptr && message_long(results, "count") > 0) {
			*spot = place_of(object_at(results, 0), "worldTransform");
			return index == 0 ? 2 : 1;
		}
	}
	return 0;
}

static void let_go() {
	if (held != nullptr) {
		if (session != nullptr) {
			((void (*)(id, SEL, id))objc_msgSend)(session, selector("removeAnchor:"), held);
		}
		message(held, "release");
		held = nullptr;
	}
	height_known = false;
	since_measured = 0;
}

// Marks the spot the model was put down on, so the phone moves the mark
// along whenever it corrects its idea of the room.
static void take_hold() {
	let_go();
	id kind = class_named("ARAnchor");
	if (kind == nullptr || session == nullptr) {
		return;
	}
	simd_float4x4 place = matrix_identity_float4x4;
	place.columns[3] = simd_make_float4(put_at.x, put_at.y, put_at.z, 1.0f);
	held = ((id(*)(id, SEL, simd_float4x4))objc_msgSend)(message(kind, "alloc"), selector("initWithTransform:"), place);
	((void (*)(id, SEL, id))objc_msgSend)(session, selector("addAnchor:"), held);
}

// Where the mark is now. The phone hands out a new copy of it every time it
// moves, so it is known by its number.
static bool find_held(id frame, simd_float4x4 *place) {
	if (held == nullptr) {
		return false;
	}
	id number_of_it = message(held, "identifier");
	id all = message(frame, "anchors");
	long count = all == nullptr ? 0 : message_long(all, "count");
	for (long index = count - 1; index >= 0; index--) {
		id one = object_at(all, index);
		if (((BOOL(*)(id, SEL, id))objc_msgSend)(message(one, "identifier"), selector("isEqual:"), number_of_it)) {
			*place = place_of(one, "transform");
			return true;
		}
	}
	return false;
}

// How high the table or floor is under the mark, by the phone's latest
// measurement: straight down, and of everything flat there the one nearest
// to where the model already stands.
static void measure_height(simd_float3 at) {
	const float reach = 0.35f;
	id kind = class_named("ARRaycastQuery");
	if (kind == nullptr) {
		return;
	}
	simd_float3 from = at;
	from.y += reach;
	simd_float3 down = { 0.0f, -1.0f, 0.0f };
	id query = ((id(*)(id, SEL, simd_float3, simd_float3, long, long))objc_msgSend)(message(kind, "alloc"),
			selector("initWithOrigin:direction:allowingTarget:alignment:"), from, down, 0L, 0L);
	if (query == nullptr) {
		return;
	}
	id results = ((id(*)(id, SEL, id))objc_msgSend)(session, selector("raycast:"), query);
	long count = results == nullptr ? 0 : message_long(results, "count");
	float about = height_known ? height : at.y;
	float nearest = reach;
	for (long index = 0; index < count; index++) {
		float y = place_of(object_at(results, index), "worldTransform").columns[3].y;
		float off = fabsf(y - about);
		if (off < nearest) {
			nearest = off;
			height = y;
			height_known = true;
		}
	}
	message(query, "release");
}

// --- The room --------------------------------------------------------------------

static bool is_a(id thing, const char *kind) {
	return ((BOOL(*)(id, SEL, id))objc_msgSend)(thing, selector("isKindOfClass:"), class_named(kind));
}

// Copies the outline of every flat thing the phone has measured, the ones
// nearest to it first when there are too many, and the loose points.
static void note_room(id frame, simd_float3 eye) {
	id all = message(frame, "anchors");
	long count = all == nullptr ? 0 : message_long(all, "count");
	float away[FLATS];
	room.flats = 0;
	for (long index = 0; index < count; index++) {
		id one = object_at(all, index);
		if (!is_a(one, "ARPlaneAnchor")) {
			continue;
		}
		id shape = message(one, "geometry");
		long corners = shape == nullptr ? 0 : message_long(shape, "boundaryVertexCount");
		const simd_float3 *corner = shape == nullptr ? nullptr
													 : ((const simd_float3 *(*)(id, SEL))objc_msgSend)(shape, selector("boundaryVertices"));
		if (corners < 3 || corner == nullptr) {
			continue;
		}
		simd_float4x4 place = place_of(one, "transform");
		simd_float3 low = corner[0];
		simd_float3 high = corner[0];
		for (long at = 1; at < corners; at++) {
			low = simd_min(low, corner[at]);
			high = simd_max(high, corner[at]);
		}
		if (high.x - low.x < 0.15f || high.z - low.z < 0.15f) {
			continue;
		}
		simd_float3 middle = (low + high) / 2.0f;
		simd_float4 there = simd_mul(place, simd_make_float4(middle.x, middle.y, middle.z, 1.0f));
		float far = simd_distance(eye, simd_make_float3(there.x, there.y, there.z)) - (high.x - low.x + high.z - low.z) / 4.0f;
		long slot = room.flats;
		if (slot == FLATS) {
			slot = 0;
			for (long other = 1; other < FLATS; other++) {
				slot = away[other] > away[slot] ? other : slot;
			}
			if (away[slot] <= far) {
				continue;
			}
		} else {
			room.flats++;
		}
		away[slot] = far;
		Flat &flat = room.flat[slot];
		flat.kind = message_long(one, "alignment") == 1 ? 2 : 1;
		flat.count = (uint32_t)(corners < EDGE ? corners : EDGE);
		for (uint32_t at = 0; at < flat.count; at++) {
			simd_float3 from = corner[corners <= EDGE ? at : at * corners / EDGE];
			simd_float4 to = simd_mul(place, simd_make_float4(from.x, from.y, from.z, 1.0f));
			flat.edge[at][0] = to.x;
			flat.edge[at][1] = to.y;
			flat.edge[at][2] = to.z;
		}
	}
	id cloud = message(frame, "rawFeaturePoints");
	long loose = cloud == nullptr ? 0 : message_long(cloud, "count");
	room.points = (uint32_t)(loose < POINTS ? loose : POINTS);
	if (loose > 0) {
		const simd_float3 *point = ((const simd_float3 *(*)(id, SEL))objc_msgSend)(cloud, selector("points"));
		const uint64_t *names = ((const uint64_t *(*)(id, SEL))objc_msgSend)(cloud, selector("identifiers"));
		for (uint32_t index = 0; index < room.points; index++) {
			long from = loose <= POINTS ? (long)index : (long)index * loose / POINTS;
			room.point[index][0] = point[from].x;
			room.point[index][1] = point[from].y;
			room.point[index][2] = point[from].z;
			room.point_number[index] = (uint32_t)(names[from] ^ (names[from] >> 32));
		}
	}
	room.number++;
}

// The battery, and how hot the phone is.
static void note_phone() {
	id device = message(class_named("UIDevice"), "currentDevice");
	if (device != nullptr) {
		((void (*)(id, SEL, BOOL))objc_msgSend)(device, selector("setBatteryMonitoringEnabled:"), YES);
		room.battery = ((float (*)(id, SEL))objc_msgSend)(device, selector("batteryLevel"));
	} else {
		room.battery = -1.0f;
	}
	id process = message(class_named("NSProcessInfo"), "processInfo");
	room.heat = responds(process, "thermalState") ? (uint32_t)message_long(process, "thermalState") : 0;
}

// --- People, cats and dogs ----------------------------------------------------------

// Where a part of the upright picture is on the screen. "box" is as Apple's
// finder gives it: shares of the picture, from its bottom left.
static Somebody on_screen(CGRect box, long way, CGAffineTransform crop) {
	double x[2] = { box.origin.x, box.origin.x + box.size.width };
	double y[2] = { 1.0 - box.origin.y, 1.0 - box.origin.y - box.size.height };
	double left = 1e9, right = -1e9, top = 1e9, bottom = -1e9;
	for (int index = 0; index < 2; index++) {
		// Back to the camera's own way up, whichever way the phone is held.
		CGPoint at = way == 4 ? CGPointMake(1.0 - x[index], 1.0 - y[index])
				: way == 1	  ? CGPointMake(y[index], 1.0 - x[index])
				: way == 2	  ? CGPointMake(1.0 - y[index], x[index])
							  : CGPointMake(x[index], y[index]);
		CGPoint to = CGPointApplyAffineTransform(at, crop);
		left = fmin(left, to.x);
		right = fmax(right, to.x);
		top = fmin(top, to.y);
		bottom = fmax(bottom, to.y);
	}
	Somebody one;
	one.kind = 1;
	one.sure = 1.0f;
	one.left = (float)left;
	one.top = (float)top;
	one.width = (float)(right - left);
	one.height = (float)(bottom - top);
	return one;
}

static float sureness(id one) {
	return ((float (*)(id, SEL))objc_msgSend)(one, selector("confidence"));
}

struct Finding {
	Somebody somebody[SEEN];
	uint32_t count;
};

// Looks for people a few times a second, and for cats and dogs now and
// then, off the main thread. The phone only says that somebody is there and
// where in the picture; the picture itself goes nowhere.
static void find_people(CVPixelBufferRef picture, long way, CGAffineTransform crop, simd_float4x4 view, double now) {
	if (finding_people || now < next_find) {
		return;
	}
	id people = class_named("VNDetectHumanRectanglesRequest");
	if (people == nullptr) {
		dlopen("/System/Library/Frameworks/Vision.framework/Vision", RTLD_LAZY);
		people = class_named("VNDetectHumanRectanglesRequest");
	}
	if (people == nullptr) {
		next_find = now + 3600.0;
		return;
	}
	if (finder == nullptr) {
		finder = dispatch_queue_create("dw_table.finder", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_UTILITY, 0));
	}
	finding_people = true;
	bool pets = finds++ % 4 == 0;
	uint32_t round = round_of_finding;
	CVPixelBufferRetain(picture);
	dispatch_async(finder, ^{
		id pool = message(message(class_named("NSAutoreleasePool"), "alloc"), "init");
		double from = CFAbsoluteTimeGetCurrent();
		Finding *found = new Finding;
		found->count = 0;
		// The camera's picture lies on its side unless the phone does.
		const uint32_t turned = way == 4 ? 3 : way == 1 ? 6 : way == 2 ? 8 : 1;
		id nothing = message(class_named("NSDictionary"), "dictionary");
		id handler = ((id(*)(id, SEL, CVPixelBufferRef, uint32_t, id))objc_msgSend)(message(class_named("VNImageRequestHandler"), "alloc"),
				selector("initWithCVPixelBuffer:orientation:options:"), picture, turned, nothing);
		id person = message(message(people, "alloc"), "init");
		id wanted = message(class_named("NSMutableArray"), "array");
		((void (*)(id, SEL, id))objc_msgSend)(wanted, selector("addObject:"), person);
		id animal = pets ? class_named("VNRecognizeAnimalsRequest") : nullptr;
		animal = animal == nullptr ? nullptr : message(message(animal, "alloc"), "init");
		if (animal != nullptr) {
			((void (*)(id, SEL, id))objc_msgSend)(wanted, selector("addObject:"), animal);
		}
		((BOOL(*)(id, SEL, id, id *))objc_msgSend)(handler, selector("performRequests:error:"), wanted, nullptr);
		for (int which = 0; which < 2; which++) {
			id request = which == 0 ? person : animal;
			id results = request == nullptr ? nullptr : message(request, "results");
			long all = results == nullptr ? 0 : message_long(results, "count");
			for (long index = 0; index < all && found->count < (uint32_t)SEEN; index++) {
				id one = object_at(results, index);
				CGRect box = ((CGRect(*)(id, SEL))BIG_ANSWER)(one, selector("boundingBox"));
				Somebody somebody = on_screen(box, way, crop);
				somebody.sure = sureness(one);
				if (which == 1) {
					id labels = message(one, "labels");
					if (labels == nullptr || message_long(labels, "count") == 0) {
						continue;
					}
					const char *name = ((const char *(*)(id, SEL))objc_msgSend)(message(object_at(labels, 0), "identifier"), selector("UTF8String"));
					somebody.kind = name != nullptr && strcmp(name, "Dog") == 0 ? 3 : 2;
				}
				found->somebody[found->count++] = somebody;
			}
		}
		if (animal != nullptr) {
			message(animal, "release");
		}
		message(person, "release");
		message(handler, "release");
		message(pool, "drain");
		CVPixelBufferRelease(picture);
		double took = CFAbsoluteTimeGetCurrent() - from;
		dispatch_async(dispatch_get_main_queue(), ^{
			if (round == round_of_finding) {
				// Pets keep their place between the looks that look for them.
				uint32_t kept = 0;
				Somebody old[SEEN];
				for (uint32_t index = 0; index < room.seen && !pets; index++) {
					if (room.somebody[index].kind != 1) {
						old[kept++] = room.somebody[index];
					}
				}
				room.seen = found->count;
				memcpy(room.somebody, found->somebody, sizeof(Somebody) * found->count);
				for (uint32_t index = 0; index < kept && room.seen < (uint32_t)SEEN; index++) {
					room.somebody[room.seen++] = old[index];
				}
				memcpy(room.seen_from, &view, sizeof(room.seen_from));
				room.looked++;
			}
			delete found;
			finding_people = false;
			// An older phone looks less often, so the game never waits for it.
			next_find = last_time + fmax(0.18, took * 3.0);
		});
	});
}

// --- What stands in front --------------------------------------------------------

static id text(const char *words) {
	return ((id(*)(id, SEL, const char *))objc_msgSend)(class_named("NSString"), selector("stringWithUTF8String:"), words);
}

// Loads the network, once: it is in the app, and needs iOS 17. An older phone
// system plays on without it.
static id load_brain() {
	id kind = class_named("MLModel");
	if (kind == nullptr) {
		dlopen("/System/Library/Frameworks/CoreML.framework/CoreML", RTLD_LAZY);
		kind = class_named("MLModel");
	}
	const char *elsewhere = getenv("DW_TABLE_BRAIN"); // The Mac's test.
	id where = elsewhere != nullptr
			? ((id(*)(id, SEL, id))objc_msgSend)(class_named("NSURL"), selector("fileURLWithPath:"), text(elsewhere))
			: ((id(*)(id, SEL, id, id))objc_msgSend)(message(class_named("NSBundle"), "mainBundle"), selector("URLForResource:withExtension:"),
					  text("DepthThings"), text("mlmodelc"));
	if (kind == nullptr || where == nullptr) {
		return nullptr;
	}
	id settings = message(message(class_named("MLModelConfiguration"), "alloc"), "init");
	// The processor and the neural engine: the graphics chip has the game.
	((void (*)(id, SEL, long))objc_msgSend)(settings, selector("setComputeUnits:"), 3L);
	id loaded = ((id(*)(id, SEL, id, id, id *))objc_msgSend)(kind, selector("modelWithContentsOfURL:configuration:error:"), where, settings, nullptr);
	message(settings, "release");
	return loaded == nullptr ? nullptr : message(loaded, "retain");
}

// How near everything in a small picture is, or nothing when it won't say.
static bool ask_brain(CVPixelBufferRef small, std::vector<float> *near) {
	id value = ((id(*)(id, SEL, CVPixelBufferRef))objc_msgSend)(class_named("MLFeatureValue"), selector("featureValueWithPixelBuffer:"), small);
	if (value == nullptr) {
		return false;
	}
	id words = ((id(*)(id, SEL, id, id))objc_msgSend)(class_named("NSDictionary"), selector("dictionaryWithObject:forKey:"), value, text("image"));
	id given = ((id(*)(id, SEL, id, id *))objc_msgSend)(message(class_named("MLDictionaryFeatureProvider"), "alloc"),
			selector("initWithDictionary:error:"), words, nullptr);
	if (given == nullptr) {
		return false;
	}
	id answer = ((id(*)(id, SEL, id, id *))objc_msgSend)(brain, selector("predictionFromFeatures:error:"), given, nullptr);
	message(given, "release");
	id depth = answer == nullptr ? nullptr : ((id(*)(id, SEL, id))objc_msgSend)(answer, selector("featureValueForName:"), text("depth"));
	CVPixelBufferRef picture = depth == nullptr ? nullptr : ((CVPixelBufferRef(*)(id, SEL))objc_msgSend)(depth, selector("imageBufferValue"));
	if (picture == nullptr || CVPixelBufferGetWidth(picture) != (size_t)THINGS_WIDTH || CVPixelBufferGetHeight(picture) != (size_t)THINGS_HEIGHT ||
			CVPixelBufferGetPixelFormatType(picture) != kCVPixelFormatType_OneComponent16Half ||
			CVPixelBufferLockBaseAddress(picture, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) {
		return false;
	}
	const uint8_t *from = (const uint8_t *)CVPixelBufferGetBaseAddress(picture);
	size_t row = CVPixelBufferGetBytesPerRow(picture);
	near->resize((size_t)THINGS_WIDTH * THINGS_HEIGHT);
	for (int y = 0; y < THINGS_HEIGHT; y++) {
		const uint16_t *line = (const uint16_t *)(from + (size_t)y * row);
		for (int x = 0; x < THINGS_WIDTH; x++) {
			(*near)[(size_t)y * THINGS_WIDTH + x] = dw_things::from_half(line[x]);
		}
	}
	CVPixelBufferUnlockBaseAddress(picture, kCVPixelBufferLock_ReadOnly);
	return true;
}

// One look at the room: what it needs, and what came out.
struct Thought {
	float view[16];
	float lens[4];
	std::vector<float> points;
	std::vector<float> corners;
	std::vector<int> how_many;
	std::vector<int> upright;
	float spot[3];
	std::vector<uint8_t> who;
	int who_width;
	int who_height;
	std::vector<uint8_t> marks;
	int found;
};

static void think(CVPixelBufferRef picture, bool turned, Thought *thought) {
	std::vector<float> near;
	CVPixelBufferRef small = nullptr;
	id nothing = message(class_named("NSDictionary"), "dictionary");
	id how = ((id(*)(id, SEL, id, id))objc_msgSend)(class_named("NSDictionary"), selector("dictionaryWithObject:forKey:"), nothing,
			(id)kCVPixelBufferIOSurfacePropertiesKey);
	bool good = CVPixelBufferCreate(nullptr, (size_t)THINGS_WIDTH, (size_t)THINGS_HEIGHT, kCVPixelFormatType_32BGRA, (CFDictionaryRef)how, &small) ==
			kCVReturnSuccess;
	if (good && CVPixelBufferLockBaseAddress(small, 0) == kCVReturnSuccess) {
		good = CVPixelBufferLockBaseAddress(picture, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess;
		if (good) {
			dw_things::shrink_picture((const uint8_t *)CVPixelBufferGetBaseAddressOfPlane(picture, 0), CVPixelBufferGetBytesPerRowOfPlane(picture, 0),
					(const uint8_t *)CVPixelBufferGetBaseAddressOfPlane(picture, 1), CVPixelBufferGetBytesPerRowOfPlane(picture, 1),
					(int)CVPixelBufferGetWidthOfPlane(picture, 0), (int)CVPixelBufferGetHeightOfPlane(picture, 0), turned, THINGS_WIDTH, THINGS_HEIGHT,
					(uint8_t *)CVPixelBufferGetBaseAddress(small), CVPixelBufferGetBytesPerRow(small));
			CVPixelBufferUnlockBaseAddress(picture, kCVPixelBufferLock_ReadOnly);
		}
		CVPixelBufferUnlockBaseAddress(small, 0);
	}
	CVPixelBufferRelease(picture); // The camera only has a few.
	good = good && ask_brain(small, &near);
	if (small != nullptr) {
		CVPixelBufferRelease(small);
	}
	thought->marks.resize(MARKS);
	thought->found = -1;
	if (!good) {
		return;
	}
	dw_things::Ask ask;
	memset(&ask, 0, sizeof(ask));
	ask.near = near.data();
	ask.width = THINGS_WIDTH;
	ask.height = THINGS_HEIGHT;
	memcpy(ask.view, thought->view, sizeof(ask.view));
	memcpy(ask.lens, thought->lens, sizeof(ask.lens));
	ask.point = (const float(*)[3])thought->points.data();
	ask.points = (int)(thought->points.size() / 3);
	ask.corner = (const float(*)[3])thought->corners.data();
	ask.corners = thought->how_many.data();
	ask.upright = thought->upright.data();
	ask.flats = (int)thought->how_many.size();
	memcpy(ask.spot, thought->spot, sizeof(ask.spot));
	ask.somebody = thought->who.empty() ? nullptr : thought->who.data();
	ask.who_width = thought->who_width;
	ask.who_height = thought->who_height;
	thought->found = dw_things::find_things(ask, &reading, thought->marks.data());
}

// Loads the network ahead of time: the first time a phone sees it, that
// takes it a few seconds.
static void wake_brain() {
	if (brain_state != 0 || thinking) {
		return;
	}
	if (thinker == nullptr) {
		thinker = dispatch_queue_create("dw_table.thinker", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INITIATED, 0));
	}
	thinking = true;
	dispatch_async(thinker, ^{
		id pool = message(message(class_named("NSAutoreleasePool"), "alloc"), "init");
		brain = load_brain();
		int now = brain == nullptr ? -1 : 1;
		message(pool, "drain");
		dispatch_async(dispatch_get_main_queue(), ^{
			brain_state = now;
			thinking = false;
		});
	});
}

static void rest_brain() {
	if (brain_state != 1) {
		return;
	}
	brain_state = 0;
	dispatch_async(thinker, ^{
		message(brain, "release");
		brain = nullptr;
		reading = { 0.0f, 0.0f, 0.0f };
	});
}

// How long until the next look: often while the phone is moved about, now and
// then while it is held still, seldom when it is hot.
static double pause_after(double took, simd_float4x4 view) {
	float turned = 0.0f;
	for (int axis = 0; axis < 3; axis++) {
		turned = fmaxf(turned, simd_distance(view.columns[axis], thought_from.columns[axis]));
	}
	bool moved = turned > 0.02f || simd_distance(view.columns[3], thought_from.columns[3]) > 0.01f;
	double least = moved ? 0.1 : 0.3;
	least = easy || room.heat >= 2 ? fmax(least, 0.35) : least;
	return fmax(least, took * (easy ? 4.0 : 2.0));
}

// Looks for things in front of the ward, once it stands somewhere.
static void find_fronts(id frame, id camera, CVPixelBufferRef picture, CVPixelBufferRef who, long way, simd_float4x4 view, simd_float3 spot) {
	wake_brain(); // It may have been sent to sleep while it was thinking.
	if (thinking || brain_state != 1 || room.heat >= 3 || (way != 3 && way != 4) || !responds(camera, "intrinsics")) {
		return;
	}
	double now = seconds();
	if (now < last_thought + pause_after(next_thought, view)) {
		return;
	}
	Thought *thought = new Thought;
	memcpy(thought->view, &view, sizeof(thought->view));
	simd_float3x3 lens = ((simd_float3x3(*)(id, SEL))BIG_ANSWER)(camera, selector("intrinsics"));
	float across = (float)THINGS_WIDTH / (float)CVPixelBufferGetWidth(picture);
	float down = (float)THINGS_HEIGHT / (float)CVPixelBufferGetHeight(picture);
	thought->lens[0] = lens.columns[0].x * across;
	thought->lens[1] = lens.columns[1].y * down;
	thought->lens[2] = way == 4 ? (float)THINGS_WIDTH - lens.columns[2].x * across : lens.columns[2].x * across;
	thought->lens[3] = way == 4 ? (float)THINGS_HEIGHT - lens.columns[2].y * down : lens.columns[2].y * down;
	id cloud = message(frame, "rawFeaturePoints");
	long loose = cloud == nullptr ? 0 : message_long(cloud, "count");
	if (loose > 0) {
		const simd_float3 *point = ((const simd_float3 *(*)(id, SEL))objc_msgSend)(cloud, selector("points"));
		long some = loose < POINTS ? loose : POINTS;
		for (long index = 0; index < some; index++) {
			simd_float3 one = point[index * loose / some];
			thought->points.insert(thought->points.end(), { one.x, one.y, one.z });
		}
	}
	for (uint32_t index = 0; index < room.flats; index++) {
		const Flat &flat = room.flat[index];
		thought->how_many.push_back((int)flat.count);
		thought->upright.push_back(flat.kind == 2 ? 1 : 0);
		thought->corners.insert(thought->corners.end(), &flat.edge[0][0], &flat.edge[0][0] + flat.count * 3);
	}
	thought->spot[0] = spot.x;
	thought->spot[1] = spot.y;
	thought->spot[2] = spot.z;
	thought->who_width = 0;
	thought->who_height = 0;
	if (who != nullptr && CVPixelBufferGetPixelFormatType(who) == kCVPixelFormatType_OneComponent8 &&
			CVPixelBufferLockBaseAddress(who, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess) {
		size_t width = CVPixelBufferGetWidth(who);
		size_t height = CVPixelBufferGetHeight(who);
		const uint8_t *from = (const uint8_t *)CVPixelBufferGetBaseAddress(who);
		if (fits(who)) {
			thought->who_width = (int)width;
			thought->who_height = (int)height;
			thought->who.resize(width * height);
			for (size_t y = 0; y < height; y++) {
				for (size_t x = 0; x < width; x++) {
					size_t to = way == 4 ? (height - 1 - y) * width + width - 1 - x : y * width + x;
					thought->who[to] = from[y * CVPixelBufferGetBytesPerRow(who) + x];
				}
			}
		}
		CVPixelBufferUnlockBaseAddress(who, kCVPixelBufferLock_ReadOnly);
	}
	thinking = true;
	thought_from = view;
	uint32_t round = round_of_finding;
	bool turned = way == 4;
	CVPixelBufferRetain(picture);
	dispatch_async(thinker, ^{
		id pool = message(message(class_named("NSAutoreleasePool"), "alloc"), "init");
		double from = seconds();
		think(picture, turned, thought);
		message(pool, "drain");
		double took = seconds() - from;
		dispatch_async(dispatch_get_main_queue(), ^{
			// Nothing can be said about this picture: the last answer grows old
			// by itself (RealThings).
			size_t place = shared_size - FRONT_ROOM;
			if (thought->found >= 0 && shared != nullptr && session != nullptr && round == round_of_finding) {
				Front front;
				front.number = ++fronts;
				front.width = (uint32_t)THINGS_WIDTH;
				front.height = (uint32_t)THINGS_HEIGHT;
				front.points = (uint32_t)thought->found;
				memcpy(front.lens, thought->lens, sizeof(front.lens));
				memcpy(front.view, thought->view, sizeof(front.view));
				memcpy(shared + place, &front, sizeof(front));
				memcpy(shared + place + sizeof(front), thought->marks.data(), MARKS);
			}
			delete thought;
			thinking = false;
			last_thought = seconds();
			next_thought = took;
		});
	});
}

// Copies the picture on a thread of its own, and then tells the game, with
// where the phone was when it was taken.
static void copy_picture(CVPixelBufferRef picture, CVPixelBufferRef who, CVPixelBufferRef how_far, Header header) {
	if (copier == nullptr) {
		copier = dispatch_queue_create("dw_table.copier", dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0));
	}
	size_t bright = (size_t)header.bright_width * header.bright_height;
	size_t colour = (size_t)header.colour_width * header.colour_height * 2;
	uint8_t *to = shared + BEFORE_PICTURE + (bright + colour + NEAR_ROOM) * header.slot;
	size_t step = shrink;
	uint32_t round = round_of_finding;
	__block Header told = header;
	copying = true;
	bool outlined = fits(who) && fits(how_far) && CVPixelBufferGetWidth(who) == CVPixelBufferGetWidth(how_far) &&
			CVPixelBufferGetHeight(who) == CVPixelBufferGetHeight(how_far) &&
			CVPixelBufferGetPixelFormatType(who) == kCVPixelFormatType_OneComponent8 &&
			CVPixelBufferGetPixelFormatType(how_far) == kCVPixelFormatType_DepthFloat32;
	if (outlined) {
		CVPixelBufferRetain(who);
		CVPixelBufferRetain(how_far);
	}
	CVPixelBufferRetain(picture);
	dispatch_async(copier, ^{
		bool copied = CVPixelBufferLockBaseAddress(picture, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess;
		if (copied) {
			copy_layer(picture, 0, 1, step, header.bright_width, header.bright_height, to);
			copy_layer(picture, 1, 2, step, header.colour_width, header.colour_height, to + bright);
			look_at_light(to, header.bright_width, header.bright_height, &told);
			CVPixelBufferUnlockBaseAddress(picture, kCVPixelBufferLock_ReadOnly);
		}
		CVPixelBufferRelease(picture);
		if (outlined) {
			bool open = CVPixelBufferLockBaseAddress(who, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess;
			bool open_far = CVPixelBufferLockBaseAddress(how_far, kCVPixelBufferLock_ReadOnly) == kCVReturnSuccess;
			size_t width = CVPixelBufferGetWidth(who);
			size_t height = CVPixelBufferGetHeight(who);
			if (open && open_far && copy_outline(who, how_far, width, height, to + bright + colour)) {
				told.near_width = (uint32_t)width;
				told.near_height = (uint32_t)height;
			}
			if (open) {
				CVPixelBufferUnlockBaseAddress(who, kCVPixelBufferLock_ReadOnly);
			}
			if (open_far) {
				CVPixelBufferUnlockBaseAddress(how_far, kCVPixelBufferLock_ReadOnly);
			}
			CVPixelBufferRelease(who);
			CVPixelBufferRelease(how_far);
		}
		dispatch_async(dispatch_get_main_queue(), ^{
			copying = false;
			if (!copied || shared == nullptr || session == nullptr || round != round_of_finding) {
				return; // The camera has been put away meanwhile.
			}
			slot = told.slot;
			memcpy(shared, &told, sizeof(told));
			memcpy(shared + sizeof(Header), &room, sizeof(room));
			number++;
			char text[16];
			snprintf(text, sizeof(text), "%010u", number);
			setenv("DW_TABLE_FRAME", text, 1);
			set_state(told.tracking == 2 ? "seeing" : "looking");
		});
	});
}

static void hand_over(id frame) {
	id camera = message(frame, "camera");
	CVPixelBufferRef picture = ((CVPixelBufferRef(*)(id, SEL))objc_msgSend)(frame, selector("capturedImage"));
	if (camera == nullptr || picture == nullptr || CVPixelBufferGetPlaneCount(picture) != 2) {
		return;
	}
	Header header;
	memset(&header, 0, sizeof(header));
	header.magic = MAGIC;
	header.number = number + 1;
	header.bright_width = (uint32_t)(CVPixelBufferGetWidthOfPlane(picture, 0) / shrink);
	header.bright_height = (uint32_t)(CVPixelBufferGetHeightOfPlane(picture, 0) / shrink);
	header.colour_width = (uint32_t)(CVPixelBufferGetWidthOfPlane(picture, 1) / shrink);
	header.colour_height = (uint32_t)(CVPixelBufferGetHeightOfPlane(picture, 1) / shrink);
	size_t bright = (size_t)header.bright_width * header.bright_height;
	size_t colour = (size_t)header.colour_width * header.colour_height * 2;
	header.near_room = (uint32_t)NEAR_ROOM;
	if (open_file(BEFORE_PICTURE + (bright + colour + NEAR_ROOM) * 2 + FRONT_ROOM)) {
		header.slot = 1 - slot;
		header.front = fronts;
		header.front_after = 2;
		long way = orientation();
		CGSize screen = CGSizeMake(screen_width, screen_height);
		header.tracking = (uint32_t)message_long(camera, "trackingState");
		simd_float4x4 view = ((simd_float4x4(*)(id, SEL, long))BIG_ANSWER)(camera, selector("viewMatrixForOrientation:"), way);
		simd_float4x4 lens = ((simd_float4x4(*)(id, SEL, long, CGSize, double, double))BIG_ANSWER)(camera,
				selector("projectionMatrixForOrientation:viewportSize:zNear:zFar:"), way, screen, 0.01, 100.0);
		CGAffineTransform crop = ((CGAffineTransform(*)(id, SEL, long, CGSize))BIG_ANSWER)(frame,
				selector("displayTransformForOrientation:viewportSize:"), way, screen);
		memcpy(header.view, &view, sizeof(header.view));
		memcpy(header.lens, &lens, sizeof(header.lens));
		header.crop[0] = (float)crop.a;
		header.crop[1] = (float)crop.b;
		header.crop[2] = (float)crop.c;
		header.crop[3] = (float)crop.d;
		header.crop[4] = (float)crop.tx;
		header.crop[5] = (float)crop.ty;
		simd_float4x4 spot = matrix_identity_float4x4;
		if (finding) {
			header.found = header.tracking == 2 ? find_spot(frame, &spot) : 0;
		} else if (find_held(frame, &spot)) {
			header.known |= 1;
			header.turn = atan2f(spot.columns[2].x, spot.columns[2].z);
			if (header.tracking == 2 && since_measured++ % 10 == 0) {
				measure_height(simd_make_float3(spot.columns[3].x, spot.columns[3].y, spot.columns[3].z));
			}
		}
		if (!finding && height_known) {
			header.known |= 2;
			header.floor = height;
		}
		header.spot[0] = spot.columns[3].x;
		header.spot[1] = spot.columns[3].y;
		header.spot[2] = spot.columns[3].z;
		id light = message(frame, "lightEstimate");
		header.brightness = light != nullptr ? (float)message_double(light, "ambientIntensity") : 1000.0f;
		header.warmth = light != nullptr ? (float)message_double(light, "ambientColorTemperature") : 6500.0f;
		if (header.tracking == 2 && since_room++ % 15 == 0) {
			simd_float4 eye = place_of(camera, "transform").columns[3];
			note_room(frame, simd_make_float3(eye.x, eye.y, eye.z));
		}
		if (since_phone++ % 30 == 0) {
			note_phone();
		}
		find_people(picture, way, crop, view, last_time);
		CVPixelBufferRef who = nullptr;
		CVPixelBufferRef how_far = nullptr;
		if (outlining && responds(frame, "segmentationBuffer") && responds(frame, "estimatedDepthData")) {
			who = ((CVPixelBufferRef(*)(id, SEL))objc_msgSend)(frame, selector("segmentationBuffer"));
			how_far = ((CVPixelBufferRef(*)(id, SEL))objc_msgSend)(frame, selector("estimatedDepthData"));
		}
		if (!finding && (header.known & 1) != 0 && header.tracking == 2) {
			simd_float3 stands = simd_make_float3(spot.columns[3].x, height_known ? height : spot.columns[3].y, spot.columns[3].z);
			find_fronts(frame, camera, picture, who, way, view, stands);
		}
		copy_picture(picture, who, how_far, header);
	}
}

static void look() {
	if (session == nullptr || copying) {
		return;
	}
	id pool = message(message(class_named("NSAutoreleasePool"), "alloc"), "init");
	id frame = message(session, "currentFrame");
	if (frame != nullptr) {
		double time = message_double(frame, "timestamp");
		// With "easy" every other picture: a steady 30 a second is better to
		// look at than anything between 20 and 50.
		if (time != last_time && (!easy || fabs(time - handed_time) > 0.025)) {
			last_time = time;
			handed_time = time;
			hand_over(frame);
		}
	}
	message(pool, "drain");
}

// --- Starting and stopping ---------------------------------------------------------

// A phone that is hot already gets a camera that takes 30 pictures a second,
// as big as the usual ones, if it has one. Chosen once: changing it on the
// way would stop the picture for a moment.
static void choose_picture_kind() {
	if (picture_kind != nullptr) {
		message(picture_kind, "release");
		picture_kind = nullptr;
	}
	id settings = class_named("ARWorldTrackingConfiguration");
	if (!easy || !responds(settings, "supportedVideoFormats")) {
		return;
	}
	id kinds = message(settings, "supportedVideoFormats");
	long count = kinds == nullptr ? 0 : message_long(kinds, "count");
	CGSize usual = CGSizeZero;
	for (long index = 0; index < count; index++) {
		id kind = object_at(kinds, index);
		CGSize size = ((CGSize(*)(id, SEL))objc_msgSend)(kind, selector("imageResolution"));
		if (index == 0) {
			usual = size;
		}
		if (size.width == usual.width && size.height == usual.height && message_long(kind, "framesPerSecond") == 30) {
			picture_kind = message(kind, "retain");
			return;
		}
	}
}

// Runs the table finder. It goes on measuring once the model has been put
// down, because its first idea of a floor is often a hand's breadth out and
// the model would slide about on the real one. A phone that is too hot or too
// old to keep up stops measuring then.
static void run(bool fresh) {
	bool planes = finding || !easy;
	id kind = class_named("ARWorldTrackingConfiguration");
	bool outlines = !easy && responds(kind, "supportsFrameSemantics:") &&
			((BOOL(*)(id, SEL, unsigned long))objc_msgSend)(kind, selector("supportsFrameSemantics:"), WITH_OUTLINES);
	if (!fresh && planes == watching_planes && outlines == outlining) {
		return;
	}
	watching_planes = planes;
	outlining = outlines;
	id settings = message(message(kind, "alloc"), "init");
	if (outlines) {
		((void (*)(id, SEL, unsigned long))objc_msgSend)(settings, selector("setFrameSemantics:"), WITH_OUTLINES);
	}
	((void (*)(id, SEL, unsigned long))objc_msgSend)(settings, selector("setPlaneDetection:"), planes ? 3UL : 0UL); // level and upright
	if (picture_kind != nullptr) {
		((void (*)(id, SEL, id))objc_msgSend)(settings, selector("setVideoFormat:"), picture_kind);
	}
	unsigned long options = fresh ? (1UL << 0) | (1UL << 1) : 0UL; // start tracking again, forget old tables
	((void (*)(id, SEL, id, unsigned long))objc_msgSend)(session, selector("runWithConfiguration:options:"), settings, options);
	message(settings, "release");
}

static void start_looking() {
	set_state("looking");
	fast_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
	dispatch_source_set_timer(fast_timer, dispatch_time(DISPATCH_TIME_NOW, 0), NSEC_PER_SEC / 120, NSEC_PER_SEC / 1000);
	dispatch_source_set_event_handler(fast_timer, ^{
		look();
	});
	dispatch_resume(fast_timer);
}

static void begin() {
	if (session != nullptr) {
		run(false);
		if (fast_timer == nullptr) {
			start_looking(); // back within KEEP_FOR: it still knows the room
		}
		return;
	}
	session = message(message(class_named("ARSession"), "alloc"), "init");
	last_time = -1.0;
	handed_time = -1.0;
	memset(&room, 0, sizeof(room));
	since_room = 0;
	since_phone = 0;
	next_find = 0.0;
	round_of_finding++;
	choose_picture_kind();
	run(true);
	start_looking();
	wake_brain();
}

static void stop_looking() {
	if (fast_timer != nullptr) {
		dispatch_source_cancel(fast_timer);
		dispatch_release(fast_timer);
		fast_timer = nullptr;
	}
	let_go();
}

static void end() {
	stop_looking();
	if (session != nullptr) {
		message(session, "pause");
		message(session, "release");
		session = nullptr;
		rest_brain();
	}
	close_file();
}

// Asks for the camera the first time, then starts.
static void ask_and_begin() {
	id device = class_named("AVCaptureDevice");
	CFStringRef video = CFSTR("vide");
	long answer = device == nullptr ? 1
									: ((long (*)(id, SEL, CFStringRef))objc_msgSend)(device, selector("authorizationStatusForMediaType:"), video);
	// 0 not asked yet, 1 restricted, 2 denied, 3 allowed.
	if (answer == 3) {
		begin();
	} else if (answer != 0) {
		set_state("denied");
	} else if (!asking) {
		asking = true;
		set_state("asking");
		((void (*)(id, SEL, CFStringRef, void (^)(BOOL)))objc_msgSend)(device,
				selector("requestAccessForMediaType:completionHandler:"), video, ^(BOOL granted) {
					dispatch_async(dispatch_get_main_queue(), ^{
						asking = false;
						if (!granted) {
							set_state("denied");
						} else if (wanted) {
							begin();
						}
					});
				});
	}
}

static void obey(const std::string &order) {
	char word[8] = "";
	unsigned int width = 0;
	unsigned int height = 0;
	unsigned int scale = 1;
	int x = 0;
	int y = 0;
	int z = 0;
	int read = 0;
	int parts = sscanf(order.c_str(), "DW1 %7s %u %u %u %d %d %d %n", word, &width, &height, &scale, &x, &y, &z, &read);
	// "again" forgets the room first: the phone has been in a pocket, and
	// its idea of where everything is came along for the walk.
	bool afresh = strcmp(word, "again") == 0;
	bool look_for_one = afresh || strcmp(word, "look") == 0;
	if (parts == 7 && (look_for_one || strcmp(word, "on") == 0) && width > 0 && height > 0 && read > 0) {
		std::string to = order.substr((size_t)read);
		if (to != path) {
			close_file();
			path = to;
		}
		wanted = true;
		bool moved = finding && !look_for_one;
		finding = look_for_one;
		put_at = simd_make_float3(x / 1000.0f, y / 1000.0f, z / 1000.0f);
		screen_width = width;
		screen_height = height;
		shrink = scale >= 2 ? 2 : 1;
		easy = scale >= 3;
		if (afresh) {
			end();
		}
		ask_and_begin();
		if (finding) {
			let_go();
		} else if (moved || held == nullptr) {
			take_hold();
		}
		return;
	}
	// Off. Nothing is read any more from here on, but the camera keeps the
	// room for a moment: from one scene to the next the phone would have to
	// find every table and floor all over again.
	wanted = false;
	round_of_finding++;
	stop_looking();
	close_file();
	ends_at = seconds() + KEEP_FOR;
	set_state("off");
}

static void tick() {
	const char *raw = getenv("DW_TABLE");
	std::string order = raw == nullptr ? std::string() : std::string(raw);
	if (!wanted && session != nullptr && seconds() > ends_at) {
		end();
	}
	if (order == last_order) {
		return;
	}
	last_order = order;
	if (supported()) {
		obey(order);
	}
}

__attribute__((constructor)) static void start() {
	dispatch_async(dispatch_get_main_queue(), ^{
		set_state(supported() ? "off" : "unsupported");
		slow_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
		if (slow_timer == nullptr) {
			return;
		}
		dispatch_source_set_timer(slow_timer, dispatch_time(DISPATCH_TIME_NOW, (int64_t)NSEC_PER_SEC), NSEC_PER_SEC / 4,
				NSEC_PER_SEC / 20);
		dispatch_source_set_event_handler(slow_timer, ^{
			tick();
		});
		dispatch_resume(slow_timer);
	});
}

} // namespace dw_table
