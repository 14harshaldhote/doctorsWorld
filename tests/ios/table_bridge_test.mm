// Runs addons/dw_table/table_ios.cpp on a Mac, without a phone (1.36.0).
//
// A Mac has no ARKit, so the classes the code asks for are pretend ones
// (pretend_arkit.h). The pictures are real photographs, and Apple's own finder (Vision, which Macs
// have too) looks for the person and the cat in them.
//
//   clang++ -std=c++17 -fblocks -fno-objc-arc -Dobjc_getClass=dw_class -o bridge \
//     tests/ios/table_bridge_test.mm addons/dw_table/table_ios.cpp \
//     -framework Foundation -framework CoreVideo -framework CoreGraphics \
//     -framework ImageIO -framework Vision -framework AppKit -framework CoreML
//   DW_TABLE_BRAIN=addons/dw_table/depth/DepthThings.mlmodelc \
//     ./bridge person.png cat.png folder-for-the-frames cup.png

#import <AppKit/AppKit.h>
#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#include <simd/simd.h>

#include <math.h>
#include <string>
#include <vector>

#include "pretend_arkit.h"

// A Mac has a camera class of its own, which would ask somebody for leave.
// Here the answer is always yes: the build gives the code dw_class instead of
// objc_getClass, and it hands over this one.
@interface PretendCamera : NSObject
@end
@implementation PretendCamera
+ (NSInteger)authorizationStatusForMediaType:(NSString *)type {
	return [type isEqualToString:@"vide"] ? 3 : 2;
}
@end

extern "C" id dw_class(const char *name) {
	return strcmp(name, "AVCaptureDevice") == 0 ? (id)[PretendCamera class] : (id)NSClassFromString(@(name));
}

@interface UIDevice : NSObject
@property(nonatomic, getter=isBatteryMonitoringEnabled) BOOL batteryMonitoringEnabled;
@end
@implementation UIDevice
+ (UIDevice *)currentDevice {
	static UIDevice *one = [[UIDevice alloc] init];
	return one;
}
- (float)batteryLevel {
	return self.batteryMonitoringEnabled ? 0.42f : -1.0f;
}
@end

// --- The test -------------------------------------------------------------------

static int wrong = 0;

static void expect(bool good, const char *what, double got = 0.0, double wanted = 0.0) {
	printf("%s  %s", good ? "ok   " : "WRONG", what);
	if (got != 0.0 || wanted != 0.0) {
		printf("  (%.4f, wanted %.4f)", got, wanted);
	}
	printf("\n");
	wrong += good ? 0 : 1;
}

static void near_to(double got, double wanted, const char *what, double within = 0.002) {
	expect(fabs(got - wanted) <= within, what, got, wanted);
}

// A photograph as the phone's camera would hand it over, filling the height.
static CVPixelBufferRef camera_picture(const char *file, float share = 1.0f) {
	const int wide = 1920, high = 1440;
	std::vector<uint8_t> pixels(wide * high * 4, 150);
	CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
	CGContextRef paper = CGBitmapContextCreate(pixels.data(), wide, high, 8, wide * 4, space, kCGImageAlphaPremultipliedLast);
	if (file != nullptr) {
		NSImage *photo = [[[NSImage alloc] initWithContentsOfFile:@(file)] autorelease];
		CGImageRef image = [photo CGImageForProposedRect:nullptr context:nil hints:nil];
		if (image == nullptr) {
			printf("WRONG  no picture in %s\n", file);
			exit(1);
		}
		double tall = high * share, broad = tall * CGImageGetWidth(image) / CGImageGetHeight(image);
		CGContextDrawImage(paper, CGRectMake((wide - broad) / 2, (high - tall) / 2, broad, tall), image);
	}
	CVPixelBufferRef out = nullptr;
	NSDictionary *how = @{(id)kCVPixelBufferIOSurfacePropertiesKey : @{}};
	CVPixelBufferCreate(nullptr, wide, high, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, (CFDictionaryRef)how, &out);
	CVPixelBufferLockBaseAddress(out, 0);
	uint8_t *bright = (uint8_t *)CVPixelBufferGetBaseAddressOfPlane(out, 0);
	uint8_t *tint = (uint8_t *)CVPixelBufferGetBaseAddressOfPlane(out, 1);
	size_t row = CVPixelBufferGetBytesPerRowOfPlane(out, 0), tint_row = CVPixelBufferGetBytesPerRowOfPlane(out, 1);
	for (int y = 0; y < high; y++) {
		for (int x = 0; x < wide; x++) {
			const uint8_t *p = &pixels[(y * wide + x) * 4];
			double l = 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2];
			bright[y * row + x] = (uint8_t)l;
			if (x % 2 == 0 && y % 2 == 0) {
				tint[y / 2 * tint_row + x] = (uint8_t)fmin(255, fmax(0, 128 + (p[2] - l) / 1.772));
				tint[y / 2 * tint_row + x + 1] = (uint8_t)fmin(255, fmax(0, 128 + (p[0] - l) / 1.402));
			}
		}
	}
	CVPixelBufferUnlockBaseAddress(out, 0);
	CGContextRelease(paper);
	CGColorSpaceRelease(space);
	return out;
}

static void wait_for(double seconds) {
	[[NSRunLoop mainRunLoop] runUntilDate:[NSDate dateWithTimeIntervalSinceNow:seconds]];
}

static NSString *frame_file;

static NSData *handed() {
	return [NSData dataWithContentsOfFile:frame_file];
}

static float number_at(NSData *from, size_t place) {
	float value = 0;
	memcpy(&value, (const uint8_t *)from.bytes + place, 4);
	return value;
}

static uint32_t count_at(NSData *from, size_t place) {
	uint32_t value = 0;
	memcpy(&value, (const uint8_t *)from.bytes + place, 4);
	return value;
}

static void order(const std::string &what) {
	setenv("DW_TABLE", (what == "off" ? "DW1 off" : what + " " + frame_file.UTF8String).c_str(), 1);
}

static const size_t ROOM = 256;
// The outline of real people behind each picture.
static const size_t OUTLINE = 256 * 192 * 2;
// What stands in front, behind both pictures.
static const size_t FRONT = 96 + 518 * 392 * 2;

// Somebody's hand, a box from the left edge of the picture: what the phone's
// own finder hands over.
static void put_a_hand(float metres) {
	CVPixelBufferCreate(nullptr, 256, 192, kCVPixelFormatType_OneComponent8, nullptr, &the_outline);
	CVPixelBufferCreate(nullptr, 256, 192, kCVPixelFormatType_DepthFloat32, nullptr, &the_distance);
	CVPixelBufferLockBaseAddress(the_outline, 0);
	CVPixelBufferLockBaseAddress(the_distance, 0);
	for (int y = 0; y < 192; y++) {
		uint8_t *line = (uint8_t *)CVPixelBufferGetBaseAddress(the_outline) + y * CVPixelBufferGetBytesPerRow(the_outline);
		float *far = (float *)((uint8_t *)CVPixelBufferGetBaseAddress(the_distance) + y * CVPixelBufferGetBytesPerRow(the_distance));
		for (int x = 0; x < 256; x++) {
			bool hand = x < 100 && y >= 60 && y < 120;
			line[x] = hand ? 255 : 0;
			far[x] = hand ? metres : 0.0f;
		}
	}
	CVPixelBufferUnlockBaseAddress(the_distance, 0);
	CVPixelBufferUnlockBaseAddress(the_outline, 0);
}

// Waits until somebody has looked at the newest picture a few times.
static NSData *looked() {
	uint32_t from = count_at(handed(), ROOM + 16);
	// The very first look loads Apple's finder, which has taken a rented Mac
	// more than twenty seconds.
	for (int tries = 0; tries < 900; tries++) {
		wait_for(0.1);
		NSData *now = handed();
		if (count_at(now, ROOM + 16) >= from + 6) {
			return now;
		}
	}
	expect(false, "somebody is looked for");
	return handed();
}

static void who(NSData *from) {
	for (uint32_t index = 0; index < count_at(from, ROOM + 12); index++) {
		size_t one = ROOM + 96 + index * 24;
		printf("       kind %u, sure %.2f, at %.2f %.2f, size %.2f %.2f\n", count_at(from, one), number_at(from, one + 4),
				number_at(from, one + 8), number_at(from, one + 12), number_at(from, one + 16), number_at(from, one + 20));
	}
}

// A cup on a table 60 cm under the phone: the network says how near every
// point is, and the table under it what that is in metres.
static void look_in_front(CVPixelBufferRef cup, NSString *folder) {
	float floor_before = the_floor, pitch_before = the_pitch;
	simd_float3 shift_before = the_shift;
	the_picture = cup;
	the_floor = -0.6f;
	the_pitch = -1.2f;
	the_shift = simd_make_float3(0, 0, 0);
	order("DW1 look 2436 1125 2 0 0 0");
	wait_for(1.0);
	order("DW1 on 2436 1125 2 0 -600 -233");
	NSData *now = nil;
	uint32_t looks = 0;
	// The first look waits for the network, and a rented Mac has neither a
	// neural engine nor much patience.
	for (int tries = 0; tries < 1200 && looks < 3; tries++) {
		wait_for(0.1);
		now = handed();
		looks = now.length > 256 ? count_at(now, 232) : 0;
	}
	expect(looks >= 3, "the phone looks for what stands in front, again and again", looks, 3);
	if (looks == 0) {
		return;
	}
	const size_t front = 256 + 10336 + 960 * 720 * 3 + OUTLINE * 2;
	expect(count_at(now, 236) == 2 && count_at(now, front) >= looks, "it is behind both pictures");
	expect(count_at(now, front + 4) == 518 && count_at(now, front + 8) == 392, "as large as the network's answer");
	near_to(number_at(now, front + 16), 1.55 * 259, "how that picture was taken", 0.5);
	near_to(number_at(now, front + 24), 259 * 0.996, "and its middle", 0.5);
	expect(memcmp((const uint8_t *)now.bytes + front + 32, (const uint8_t *)now.bytes + 32, 64) == 0, "from where the phone was");
	const uint8_t *marks = (const uint8_t *)now.bytes + front + 96;
	uint32_t found = count_at(now, front + 12);
	expect(found > 40000 && found < 110000, "a cup's worth of the picture", found, 73000);
	size_t rim = (45 * 518 + 240) * 2, inside = (110 * 518 + 240) * 2, table = (330 * 518 + 470) * 2;
	expect(marks[rim] == 255 && marks[inside] == 255, "the cup stands in front, rim and all");
	expect(marks[table] == 0, "the table doesn't");
	double far = 0.15 * exp((marks[inside + 1] - 1) / 254.0 * log(12.0 / 0.15));
	expect(far > 0.35 && far < 0.62, "it is nearer than the table", far, 0.5);
	[now writeToFile:[folder stringByAppendingPathComponent:@"cup.frame"] atomically:YES];
	double from = CFAbsoluteTimeGetCurrent();
	uint32_t before = count_at(handed(), 232);
	wait_for(6.0);
	printf("       %.2f looks a second\n", (count_at(handed(), 232) - before) / (CFAbsoluteTimeGetCurrent() - from));
	the_floor = floor_before;
	the_pitch = pitch_before;
	the_shift = shift_before;
}

int main(int count, const char **words) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	@autoreleasepool {
		NSString *folder = @(words[3]);
		[[NSFileManager defaultManager] createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
		frame_file = [[folder stringByAppendingPathComponent:@"table frame"] retain];
		CVPixelBufferRef empty = camera_picture(nullptr), person = camera_picture(words[1]), cat = camera_picture(words[2]), small = camera_picture(words[1], 0.4f);
		the_picture = empty;
		wait_for(1.5);
		expect(strcmp(getenv("DW_TABLE_STATE"), "off") == 0, "off to begin with");
		order("DW1 look 2436 1125 1 0 0 0");
		wait_for(1.5);
		expect(strcmp(getenv("DW_TABLE_STATE"), "seeing") == 0, "seeing");
		expect(runs == 1 && planes_wanted == 3, "level and upright planes");
		NSData *now = handed();
		expect(now.length == 256 + 10336 + 1920 * 1440 * 3 + OUTLINE * 2 + FRONT, "the file has room for two pictures", now.length,
				256 + 10336 + 1920 * 1440 * 3 + OUTLINE * 2 + FRONT);
		expect(outlines_wanted == 3 && count_at(now, 220) == 0 && count_at(now, 228) == OUTLINE, "nobody's outline yet");
		if (now.length == 0) {
			printf("Nothing to read: it is \"%s\".\n", getenv("DW_TABLE_STATE"));
			return 1;
		}
		expect(count_at(now, 24) == 2 && count_at(now, 28) == 2, "sure, and a measured floor");
		float down = 0.8f;
		near_to(number_at(now, 188), -1.40, "the floor's height");
		near_to(number_at(now, 192), -1.40 / tanf(down), "the spot ahead");
		near_to(number_at(now, 96), 1.55, "the lens");
		near_to(number_at(now, 96 + 32), 0.004, "the lens is a little off the middle");
		near_to(number_at(now, 248), 420, "the light");
		expect(count_at(now, ROOM + 4) == 2, "two flat things", count_at(now, ROOM + 4), 2);
		expect(count_at(now, ROOM + 288) == 1 && count_at(now, ROOM + 288 + 152) == 2, "one level, one upright");
		expect(count_at(now, ROOM + 288 + 4) == 12, "an outline of twelve corners");
		near_to(number_at(now, ROOM + 288 + 8 + 4), -1.40, "a corner is on the floor");
		near_to(number_at(now, ROOM + 288 + 152 + 8 + 8), -3.0, "the wall is where it is");
		expect(count_at(now, ROOM + 8) == 60, "the loose points");
		near_to(number_at(now, ROOM + 3936), 1.5, "a point of the chair");
		expect(count_at(now, ROOM + 8736) == ((1u) ^ 7u), "the point's number");
		near_to(number_at(now, ROOM + 20), 0.42, "the battery");
		near_to(number_at(now, 212), 150.0 / 255.0, "how bright the picture is", 0.01);
		near_to(number_at(now, 216), 0.0, "and that there is nothing in it", 0.005);
		bool other_half = false;
		uint32_t half = count_at(now, 208);
		for (int tries = 0; tries < 60 && !other_half; tries++) {
			wait_for(0.02);
			other_half = count_at(handed(), 208) != half;
		}
		expect(other_half, "the pictures take turns in the file");
		[now writeToFile:[folder stringByAppendingPathComponent:@"looking.frame"] atomically:YES];

		now = looked();
		expect(count_at(now, ROOM + 12) == 0, "nobody in an empty room", count_at(now, ROOM + 12));
		who(now);
		the_picture = person;
		now = looked();
		expect(count_at(now, ROOM + 12) >= 1 && count_at(now, ROOM + 96) == 1, "a person is seen", count_at(now, ROOM + 12), 1);
		who(now);
		float left = number_at(now, ROOM + 104), wide = number_at(now, ROOM + 112);
		expect(left > 0.05 && left + wide < 0.95 && wide > 0.1, "about where they are");
		expect(number_at(now, 216) > 0.1, "there is something to see now", number_at(now, 216), 0.1);
		[now writeToFile:[folder stringByAppendingPathComponent:@"person.frame"] atomically:YES];
		the_picture = small;
		now = looked();
		expect(count_at(now, ROOM + 12) >= 1 && count_at(now, ROOM + 96) == 1, "a person across the room is seen", count_at(now, ROOM + 12), 1);
		who(now);
		the_picture = cat;
		now = looked();
		bool found = false;
		for (uint32_t index = 0; index < count_at(now, ROOM + 12); index++) {
			found = found || count_at(now, ROOM + 96 + index * 24) == 2;
		}
		expect(found, "a cat is seen");
		who(now);
		the_picture = empty;
		now = looked();
		expect(count_at(now, ROOM + 12) == 0, "and gone again", count_at(now, ROOM + 12));

		order("DW1 on 2436 1125 1 100 -1400 -1300");
		wait_for(1.0);
		now = handed();
		expect(runs == 1, "the camera doesn't start again when the table is put down", runs, 1);
		expect(count_at(now, 28) == 0 && count_at(now, 204) == 3, "the spot is held and measured");
		near_to(number_at(now, 184), 0.1, "where it was put, across");
		near_to(number_at(now, 192), -1.3, "where it was put, ahead");
		near_to(number_at(now, 200), -1.40, "its height");
		near_to(number_at(now, 196), 0.0, "not turned");
		the_floor = -1.33f;
		wait_for(0.6);
		now = handed();
		near_to(number_at(now, 200), -1.33, "the phone learns the floor is higher");
		the_shift = simd_make_float3(0.05f, 0, 0.02f);
		wait_for(0.4);
		now = handed();
		near_to(number_at(now, 184), 0.15, "the map shifts and the mark goes with it");
		the_tracking = 1;
		wait_for(0.4);
		expect(strcmp(getenv("DW_TABLE_STATE"), "looking") == 0, "lost for a moment");
		the_tracking = 2;
		order("DW1 on 2436 1125 2 100 -1400 -1300");
		wait_for(1.0);
		now = handed();
		expect(runs == 1 && planes_wanted == 3, "a slow phone goes on measuring", runs, 1);
		expect(now.length == 256 + 10336 + 960 * 720 * 3 + OUTLINE * 2 + FRONT, "and gets half pictures", now.length,
				256 + 10336 + 960 * 720 * 3 + OUTLINE * 2 + FRONT);
		// Four points of the picture are one of the half: their average.
		CVPixelBufferLockBaseAddress(person, kCVPixelBufferLock_ReadOnly);
		the_picture = person;
		wait_for(0.4);
		now = handed();
		const uint8_t *big = (const uint8_t *)CVPixelBufferGetBaseAddressOfPlane(person, 0);
		size_t big_row = CVPixelBufferGetBytesPerRowOfPlane(person, 0);
		const uint8_t *halved = (const uint8_t *)now.bytes + 256 + 10336 + count_at(now, 208) * (size_t)(960 * 720 * 3 / 2 + OUTLINE);
		int off = 0;
		for (int y = 0; y < 720; y++) {
			for (int x = 0; x < 960; x++) {
				const uint8_t *four = big + y * 2 * big_row + x * 2;
				off += halved[y * 960 + x] != (uint8_t)((four[0] + four[1] + four[big_row] + four[big_row + 1] + 2) >> 2);
			}
		}
		CVPixelBufferUnlockBaseAddress(person, kCVPixelBufferLock_ReadOnly);
		expect(off == 0, "every point is the average of its four", off, 0);
		the_picture = empty;
		// A hand in front of the camera, 40 cm away.
		put_a_hand(0.4f);
		wait_for(0.4);
		now = handed();
		expect(count_at(now, 220) == 256 && count_at(now, 224) == 192, "a hand has an outline", count_at(now, 220), 256);
		const uint8_t *outline = (const uint8_t *)now.bytes + 256 + 10336 + 960 * 720 * 3 / 2 +
				count_at(now, 208) * (size_t)(960 * 720 * 3 / 2 + OUTLINE);
		size_t in_hand = (90 * 256 + 50) * 2, beside = (90 * 256 + 100) * 2, corner = (59 * 256 + 100) * 2, clear = (90 * 256 + 102) * 2;
		expect(outline[in_hand] == 255 && outline[beside] == 0 && outline[clear] == 0, "somebody, and nobody beside them");
		near_to(0.15 * exp((outline[in_hand + 1] - 1) / 254.0 * log(12.0 / 0.15)), 0.4, "how far away it is", 0.01);
		expect(outline[beside + 1] == outline[in_hand + 1] && outline[corner + 1] == outline[in_hand + 1] && outline[clear + 1] == 0,
				"the distance goes on for one point past the edge");
		[now writeToFile:[folder stringByAppendingPathComponent:@"hand.frame"] atomically:YES];
		the_outline = nullptr;
		the_distance = nullptr;
		if (count > 4) {
			look_in_front(camera_picture(words[4]), folder);
			the_picture = empty;
			order("DW1 look 2436 1125 2 0 0 0");
			wait_for(0.6);
			order("DW1 on 2436 1125 2 100 -1400 -1300");
			wait_for(0.6);
		}
		order("DW1 on 2436 1125 3 100 -1400 -1300");
		wait_for(1.0);
		now = handed();
		expect(runs == 2 && planes_wanted == 0, "a phone that has had enough stops measuring", runs, 2);
		expect(outlines_wanted == 0 && count_at(now, 220) == 0, "and draws no outlines", outlines_wanted, 0);
		near_to(number_at(now, 184), 0.15, "still held");
		[now writeToFile:[folder stringByAppendingPathComponent:@"held.frame"] atomically:YES];
		order("DW1 again 2436 1125 3 0 0 0");
		wait_for(1.2);
		now = handed();
		expect(runs == 3 && planes_wanted == 3, "after a walk it all starts afresh", runs, 3);
		expect(speed_wanted == 30, "with a camera that takes it easy", speed_wanted, 30);
		expect(count_at(now, 28) == 2, "looking for the floor again");
		order("off");
		wait_for(0.8);
		expect(![[NSFileManager defaultManager] fileExistsAtPath:frame_file], "nothing is left behind");
		expect(strcmp(getenv("DW_TABLE_STATE"), "off") == 0, "off again");
		// From one scene to the next: nothing is read in between, and the
		// camera still knows the room.
		order("DW1 look 2436 1125 3 0 0 0");
		wait_for(1.2);
		now = handed();
		expect(runs == 3, "back within a moment, nothing starts over", runs, 3);
		expect(now.length > 256 && strcmp(getenv("DW_TABLE_STATE"), "seeing") == 0, "and there is a picture again");
		order("off");
		wait_for(4.5);
		expect(strcmp(getenv("DW_TABLE_STATE"), "off") == 0, "off");
		order("DW1 look 2436 1125 3 0 0 0");
		wait_for(1.2);
		expect(runs == 4, "much later it looks at everything afresh", runs, 4);
		order("off");
		wait_for(0.8);
	}
	printf(wrong == 0 ? "All good.\n" : "%d wrong.\n", wrong);
	return wrong == 0 ? 0 : 1;
}
