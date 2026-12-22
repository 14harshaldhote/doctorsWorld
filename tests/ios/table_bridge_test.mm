// Runs addons/dw_table/table_ios.cpp on a Mac, without a phone (1.36.0).
//
// A Mac has no ARKit, so the classes the code asks for are written here: a
// session in a pretend room whose floor turns out higher than it first
// seemed, whose map shifts a little, and which has a wall and a chair. The
// pictures are real photographs, and Apple's own finder (Vision, which Macs
// have too) looks for the person and the cat in them.
//
//   clang++ -std=c++17 -fblocks -fno-objc-arc -Dobjc_getClass=dw_class -o bridge \
//     tests/ios/table_bridge_test.mm addons/dw_table/table_ios.cpp \
//     -framework Foundation -framework CoreVideo -framework CoreGraphics \
//     -framework ImageIO -framework Vision -framework AppKit
//   ./bridge person.png cat.png folder-for-the-frames

#import <AppKit/AppKit.h>
#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#include <simd/simd.h>

#include <math.h>
#include <string>
#include <vector>

// The pretend room, which the test changes as it goes.
static float the_floor = -1.40f;
static simd_float3 the_shift = { 0, 0, 0 };
static CVPixelBufferRef the_picture = nullptr;
static long the_tracking = 2;
static int runs = 0;
static unsigned long planes_wanted = 0;

static simd_float4x4 at(float x, float y, float z) {
	simd_float4x4 place = matrix_identity_float4x4;
	place.columns[3] = simd_make_float4(x, y, z, 1);
	return place;
}

@interface ARWorldTrackingConfiguration : NSObject
@property(nonatomic) NSUInteger planeDetection;
@end
@implementation ARWorldTrackingConfiguration
+ (BOOL)isSupported {
	return YES;
}
@end

@interface ARAnchor : NSObject
@property(nonatomic, retain) NSUUID *identifier;
@property(nonatomic) simd_float4x4 transform;
- (instancetype)initWithTransform:(simd_float4x4)transform;
@end
@implementation ARAnchor
- (instancetype)initWithTransform:(simd_float4x4)transform {
	self = [super init];
	self.identifier = [NSUUID UUID];
	self.transform = transform;
	return self;
}
@end

@interface ARPlaneGeometry : NSObject {
@public
	std::vector<simd_float3> edge;
}
@end
@implementation ARPlaneGeometry
- (NSUInteger)boundaryVertexCount {
	return edge.size();
}
- (const simd_float3 *)boundaryVertices {
	return edge.data();
}
@end

@interface ARPlaneAnchor : ARAnchor
@property(nonatomic) NSInteger alignment;
@property(nonatomic, retain) ARPlaneGeometry *geometry;
@end
@implementation ARPlaneAnchor
@end

@interface ARPointCloud : NSObject
@end
@implementation ARPointCloud
static simd_float3 cloud[60];
static uint64_t names[60];
- (NSUInteger)count {
	return 60;
}
- (const simd_float3 *)points {
	for (int index = 0; index < 60; index++) {
		cloud[index] = simd_make_float3(1.5f + 0.01f * (index % 10), the_floor + 0.4f + 0.01f * (index / 10), 0.5f);
	}
	return cloud;
}
- (const uint64_t *)identifiers {
	for (int index = 0; index < 60; index++) {
		names[index] = 0x100000000ULL * (index + 1) + 7;
	}
	return names;
}
@end

@interface ARRaycastQuery : NSObject
@property(nonatomic) simd_float3 origin;
@property(nonatomic) simd_float3 direction;
@property(nonatomic) long target;
@property(nonatomic) long alignment;
@end
@implementation ARRaycastQuery
- (instancetype)initWithOrigin:(simd_float3)origin direction:(simd_float3)direction allowingTarget:(long)target alignment:(long)alignment {
	self = [super init];
	self.origin = origin;
	self.direction = direction;
	self.target = target;
	self.alignment = alignment;
	return self;
}
@end

@interface ARRaycastResult : NSObject
@property(nonatomic) simd_float4x4 worldTransform;
@end
@implementation ARRaycastResult
@end

@interface ARLightEstimate : NSObject
@end
@implementation ARLightEstimate
- (CGFloat)ambientIntensity {
	return 420.0;
}
- (CGFloat)ambientColorTemperature {
	return 4200.0;
}
@end

@interface ARCamera : NSObject
@end
@implementation ARCamera
- (NSInteger)trackingState {
	return the_tracking;
}
- (simd_float4x4)transform {
	// A phone 1.2 m in front of the spot, looking down at it.
	float down = -0.8f;
	simd_float4x4 turned = matrix_identity_float4x4;
	turned.columns[1] = simd_make_float4(0, cosf(down), sinf(down), 0);
	turned.columns[2] = simd_make_float4(0, -sinf(down), cosf(down), 0);
	turned.columns[3] = simd_make_float4(the_shift.x, 0, the_shift.z, 1);
	return turned;
}
- (simd_float4x4)viewMatrixForOrientation:(NSInteger)way {
	return simd_inverse([self transform]);
}
- (simd_float4x4)projectionMatrixForOrientation:(NSInteger)way viewportSize:(CGSize)size zNear:(CGFloat)near zFar:(CGFloat)far {
	simd_float4x4 lens = matrix_identity_float4x4;
	lens.columns[0].x = 1.55f;
	lens.columns[1].y = (float)(1.55 * size.width / size.height);
	lens.columns[2] = simd_make_float4(0.004f, -0.006f, (float)(-(far + near) / (far - near)), -1);
	lens.columns[3] = simd_make_float4(0, 0, (float)(-2 * far * near / (far - near)), 0);
	return lens;
}
@end

@interface ARFrame : NSObject
@property(nonatomic) NSTimeInterval timestamp;
@property(nonatomic, retain) NSArray *anchors;
@end
@implementation ARFrame
- (ARCamera *)camera {
	return [[[ARCamera alloc] init] autorelease];
}
- (CVPixelBufferRef)capturedImage {
	return the_picture;
}
- (ARLightEstimate *)lightEstimate {
	return [[[ARLightEstimate alloc] init] autorelease];
}
- (ARPointCloud *)rawFeaturePoints {
	return [[[ARPointCloud alloc] init] autorelease];
}
- (ARRaycastQuery *)raycastQueryFromPoint:(CGPoint)point allowingTarget:(long)target alignment:(long)alignment {
	NSCAssert(point.x == 0.5 && point.y == 0.5, @"the middle");
	simd_float4x4 eye = [[self camera] transform];
	return [[[ARRaycastQuery alloc] initWithOrigin:eye.columns[3].xyz direction:-eye.columns[2].xyz allowingTarget:target alignment:alignment] autorelease];
}
- (CGAffineTransform)displayTransformForOrientation:(NSInteger)way viewportSize:(CGSize)size {
	// The picture (4:3) fills a wider screen: its top and bottom are cut.
	double tall = (size.width / size.height) / (4.0 / 3.0);
	return CGAffineTransformMake(1, 0, 0, tall, 0, 0.5 - tall / 2);
}
@end

@interface ARSession : NSObject {
	NSMutableArray *_added;
	double _time;
}
@end
@implementation ARSession
- (void)runWithConfiguration:(ARWorldTrackingConfiguration *)settings options:(NSUInteger)options {
	runs++;
	planes_wanted = settings.planeDetection;
}
- (void)pause {
}
- (void)addAnchor:(ARAnchor *)anchor {
	_added = _added ?: [[NSMutableArray alloc] init];
	[_added addObject:anchor];
}
- (void)removeAnchor:(ARAnchor *)anchor {
	[_added removeObject:anchor];
}
- (ARPlaneAnchor *)flat:(simd_float4x4)place way:(NSInteger)way corners:(int)corners wide:(float)wide {
	ARPlaneAnchor *flat = [[[ARPlaneAnchor alloc] initWithTransform:place] autorelease];
	flat.alignment = way;
	flat.geometry = [[[ARPlaneGeometry alloc] init] autorelease];
	for (int index = 0; index < corners; index++) {
		float turn = 2 * M_PI * index / corners;
		flat.geometry->edge.push_back(simd_make_float3(wide * cosf(turn), 0, wide * sinf(turn)));
	}
	return flat;
}
- (ARFrame *)currentFrame {
	ARFrame *frame = [[[ARFrame alloc] init] autorelease];
	_time += 1.0 / 60.0;
	frame.timestamp = _time;
	NSMutableArray *all = [NSMutableArray array];
	[all addObject:[self flat:at(the_shift.x, the_floor, the_shift.z - 1.2f) way:0 corners:30 wide:2.0f]];
	// A wall: its own "up" points out of it, into the room.
	simd_float4x4 wall = matrix_identity_float4x4;
	wall.columns[1] = simd_make_float4(0, 0, 1, 0);
	wall.columns[2] = simd_make_float4(0, -1, 0, 0);
	wall.columns[3] = simd_make_float4(the_shift.x, the_floor + 1.0f, the_shift.z - 3.0f, 1);
	[all addObject:[self flat:wall way:1 corners:4 wide:0.9f]];
	for (ARAnchor *anchor in _added) {
		// ARKit hands out a new copy when it has moved a mark.
		simd_float4x4 place = anchor.transform;
		place.columns[3] += simd_make_float4(the_shift, 0);
		ARAnchor *copy = [[[ARAnchor alloc] initWithTransform:place] autorelease];
		copy.identifier = anchor.identifier;
		[all addObject:copy];
	}
	frame.anchors = all;
	return frame;
}
- (NSArray *)raycast:(ARRaycastQuery *)query {
	if (query.target == 1 || query.direction.y > -0.01f) {
		return @[];
	}
	float far = (the_floor - query.origin.y) / query.direction.y;
	ARRaycastResult *hit = [[[ARRaycastResult alloc] init] autorelease];
	simd_float3 to = query.origin + query.direction * far;
	hit.worldTransform = at(to.x, to.y, to.z);
	return far > 0 ? @[ hit ] : @[];
}
@end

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

// Waits until somebody has looked at the newest picture a few times.
static NSData *looked() {
	uint32_t from = count_at(handed(), ROOM + 16);
	for (int tries = 0; tries < 200; tries++) {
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
		expect(now.length == 256 + 10336 + 1920 * 1440 * 3 / 2, "the file's size", now.length, 256 + 10336 + 1920 * 1440 * 3 / 2);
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
		expect(runs == 2 && planes_wanted == 0, "a slow phone stops measuring");
		expect(now.length == 256 + 10336 + 960 * 720 * 3 / 2, "and gets half pictures", now.length, 256 + 10336 + 960 * 720 * 3 / 2);
		near_to(number_at(now, 184), 0.15, "still held");
		[now writeToFile:[folder stringByAppendingPathComponent:@"held.frame"] atomically:YES];
		order("off");
		wait_for(0.8);
		expect(![[NSFileManager defaultManager] fileExistsAtPath:frame_file], "nothing is left behind");
		expect(strcmp(getenv("DW_TABLE_STATE"), "off") == 0, "off again");
	}
	printf(wrong == 0 ? "All good.\n" : "%d wrong.\n", wrong);
	return wrong == 0 ? 0 : 1;
}
