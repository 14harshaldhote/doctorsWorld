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
// where all of this code runs too, so a picture is never half written when
// the game reads it:
//
//   DW_TABLE        written by the game, read here four times a second:
//                     DW1 look WIDTH HEIGHT SCALE FILE   (find a table)
//                     DW1 on WIDTH HEIGHT SCALE FILE     (found: just follow)
//                     DW1 off
//                   WIDTH and HEIGHT are the screen's, in pixels. SCALE is 1
//                   for whole pictures, 2 for half of them each way.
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
#include <objc/message.h>
#include <objc/objc.h>
#include <objc/runtime.h>
#include <simd/simd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <unistd.h>

#include <string>

namespace dw_table {

// What the file starts with, before the picture's brightness (one byte a
// point) and colour (two bytes a point). TableLink.read reads the same.
struct Header {
	uint32_t magic; // 0: "DWT1"
	uint32_t number; // 4
	uint32_t bright_width; // 8
	uint32_t bright_height; // 12
	uint32_t colour_width; // 16
	uint32_t colour_height; // 20
	uint32_t tracking; // 24: 0 not at all, 1 unsure, 2 sure
	uint32_t found; // 28: 1 when the middle of the screen is on a table
	float view[16]; // 32: from the room to the phone, column by column
	float lens[16]; // 96: the projection for this screen
	float crop[6]; // 160: from the picture to the screen
	float spot[16]; // 184: the place on the table
	float brightness; // 248: about 1000 in an ordinary room
	float warmth; // 252: the light's colour temperature
};
static_assert(sizeof(Header) == 256, "the game reads this many bytes");

static const uint32_t MAGIC = 0x31545744;

static std::string last_order;
static bool wanted = false;
static bool finding = false;
static bool asking = false;
static double screen_width = 0.0;
static double screen_height = 0.0;
static size_t shrink = 1;
static std::string path;

static dispatch_source_t slow_timer = nullptr;
static dispatch_source_t fast_timer = nullptr;
static id session = nullptr;
static double last_time = -1.0;
static uint32_t number = 0;

static int file = -1;
static uint8_t *shared = nullptr;
static size_t shared_size = 0;

static id class_named(const char *name) {
	return (id)objc_getClass(name);
}

static SEL selector(const char *name) {
	return sel_registerName(name);
}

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

// Copies one layer of the picture, without the padding at the end of each
// row. "parts" is how many bytes a point has. With step 2 every four points
// become one.
static void copy_layer(CVPixelBufferRef picture, size_t layer, size_t parts, size_t step, size_t width, size_t height,
		uint8_t *to) {
	const uint8_t *from = (const uint8_t *)CVPixelBufferGetBaseAddressOfPlane(picture, layer);
	size_t row = CVPixelBufferGetBytesPerRowOfPlane(picture, layer);
	for (size_t y = 0; y < height; y++) {
		const uint8_t *line = from + y * step * row;
		uint8_t *out = to + y * width * parts;
		if (step == 1) {
			memcpy(out, line, width * parts);
			continue;
		}
		const uint8_t *below = line + row;
		for (size_t x = 0; x < width; x++) {
			for (size_t part = 0; part < parts; part++) {
				size_t at = x * 2 * parts + part;
				out[x * parts + part] = (uint8_t)((line[at] + line[at + parts] + below[at] + below[at + parts] + 2) >> 2);
			}
		}
	}
}

// --- One picture ---------------------------------------------------------------

// The table under the middle of the screen: one the phone has already
// measured if there is one, or its best guess.
static bool find_spot(id frame, simd_float4x4 *spot) {
	if (!responds(frame, "raycastQueryFromPoint:allowingTarget:alignment:")) {
		return false;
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
			id best = ((id(*)(id, SEL, unsigned long))objc_msgSend)(results, selector("objectAtIndex:"), 0UL);
			*spot = ((simd_float4x4(*)(id, SEL))objc_msgSend)(best, selector("worldTransform"));
			return true;
		}
	}
	return false;
}

static void hand_over(id frame) {
	id camera = message(frame, "camera");
	CVPixelBufferRef picture = ((CVPixelBufferRef(*)(id, SEL))objc_msgSend)(frame, selector("capturedImage"));
	if (camera == nullptr || picture == nullptr || CVPixelBufferGetPlaneCount(picture) != 2) {
		return;
	}
	if (CVPixelBufferLockBaseAddress(picture, kCVPixelBufferLock_ReadOnly) != kCVReturnSuccess) {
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
	if (open_file(sizeof(Header) + bright + colour)) {
		copy_layer(picture, 0, 1, shrink, header.bright_width, header.bright_height, shared + sizeof(Header));
		copy_layer(picture, 1, 2, shrink, header.colour_width, header.colour_height, shared + sizeof(Header) + bright);
		long way = orientation();
		CGSize screen = CGSizeMake(screen_width, screen_height);
		header.tracking = (uint32_t)message_long(camera, "trackingState");
		simd_float4x4 view = ((simd_float4x4(*)(id, SEL, long))objc_msgSend)(camera, selector("viewMatrixForOrientation:"), way);
		simd_float4x4 lens = ((simd_float4x4(*)(id, SEL, long, CGSize, double, double))objc_msgSend)(camera,
				selector("projectionMatrixForOrientation:viewportSize:zNear:zFar:"), way, screen, 0.01, 100.0);
		CGAffineTransform crop = ((CGAffineTransform(*)(id, SEL, long, CGSize))objc_msgSend)(frame,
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
		header.found = finding && header.tracking == 2 && find_spot(frame, &spot) ? 1 : 0;
		memcpy(header.spot, &spot, sizeof(header.spot));
		id light = message(frame, "lightEstimate");
		header.brightness = light != nullptr ? (float)message_double(light, "ambientIntensity") : 1000.0f;
		header.warmth = light != nullptr ? (float)message_double(light, "ambientColorTemperature") : 6500.0f;
		memcpy(shared, &header, sizeof(header));
		number++;
		char text[16];
		snprintf(text, sizeof(text), "%010u", number);
		setenv("DW_TABLE_FRAME", text, 1);
		set_state(header.tracking == 2 ? "seeing" : "looking");
	}
	CVPixelBufferUnlockBaseAddress(picture, kCVPixelBufferLock_ReadOnly);
}

static void look() {
	if (session == nullptr) {
		return;
	}
	id pool = message(message(class_named("NSAutoreleasePool"), "alloc"), "init");
	id frame = message(session, "currentFrame");
	if (frame != nullptr) {
		double time = message_double(frame, "timestamp");
		if (time != last_time) {
			last_time = time;
			hand_over(frame);
		}
	}
	message(pool, "drain");
}

// --- Starting and stopping ---------------------------------------------------------

// Runs the table finder, or carries on without looking for more tables once
// the model has been put down (easier on the battery).
static void run(bool fresh) {
	id settings = message(message(class_named("ARWorldTrackingConfiguration"), "alloc"), "init");
	((void (*)(id, SEL, unsigned long))objc_msgSend)(settings, selector("setPlaneDetection:"), finding ? 1UL : 0UL);
	unsigned long options = fresh ? (1UL << 0) | (1UL << 1) : 0UL; // start tracking again, forget old tables
	((void (*)(id, SEL, id, unsigned long))objc_msgSend)(session, selector("runWithConfiguration:options:"), settings, options);
	message(settings, "release");
}

static void begin() {
	if (session != nullptr) {
		run(false);
		return;
	}
	session = message(message(class_named("ARSession"), "alloc"), "init");
	last_time = -1.0;
	run(true);
	set_state("looking");
	fast_timer = dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, dispatch_get_main_queue());
	dispatch_source_set_timer(fast_timer, dispatch_time(DISPATCH_TIME_NOW, 0), NSEC_PER_SEC / 120, NSEC_PER_SEC / 1000);
	dispatch_source_set_event_handler(fast_timer, ^{
		look();
	});
	dispatch_resume(fast_timer);
}

static void end() {
	if (fast_timer != nullptr) {
		dispatch_source_cancel(fast_timer);
		dispatch_release(fast_timer);
		fast_timer = nullptr;
	}
	if (session != nullptr) {
		message(session, "pause");
		message(session, "release");
		session = nullptr;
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
	int read = 0;
	int parts = sscanf(order.c_str(), "DW1 %7s %u %u %u %n", word, &width, &height, &scale, &read);
	bool look_for_one = strcmp(word, "look") == 0;
	if (parts == 4 && (look_for_one || strcmp(word, "on") == 0) && width > 0 && height > 0 && read > 0) {
		std::string to = order.substr((size_t)read);
		if (to != path) {
			close_file();
			path = to;
		}
		wanted = true;
		finding = look_for_one;
		screen_width = width;
		screen_height = height;
		shrink = scale == 2 ? 2 : 1;
		ask_and_begin();
		return;
	}
	wanted = false;
	end();
	set_state("off");
}

static void tick() {
	const char *raw = getenv("DW_TABLE");
	std::string order = raw == nullptr ? std::string() : std::string(raw);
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
