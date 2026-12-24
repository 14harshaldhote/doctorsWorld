// A pretend ARKit (1.36.0): the few classes addons/dw_table/table_ios.cpp asks
// for, in a pretend room whose floor turns out higher than it first seemed,
// whose map shifts a little, and which has a wall and a chair. The Mac test
// (table_bridge_test.mm) uses it because a Mac has no ARKit, the simulated
// iPhone (pretend_phone.mm) because its ARKit has no camera.

#pragma once

#import <CoreVideo/CoreVideo.h>
#import <Foundation/Foundation.h>
#include <simd/simd.h>

#include <math.h>
#include <vector>

// The pretend room, which whoever includes this changes as they go.
static float the_floor = -1.40f;
static simd_float3 the_shift = { 0, 0, 0 };
static CVPixelBufferRef the_picture = nullptr;
static long the_tracking = 2;
static float the_pitch = -0.8f;
// Whether the pretend phone has found its floor and its wall yet.
static bool the_flats = true;
static int runs = 0;
// Who is in the picture by the phone's own finder, and how far away.
static CVPixelBufferRef the_outline = nullptr;
static CVPixelBufferRef the_distance = nullptr;
static unsigned long outlines_wanted = 0;
static unsigned long planes_wanted = 0;
// The speed the camera was asked for, or 0 for its usual one.
static long speed_wanted = 0;

static simd_float4x4 at(float x, float y, float z) {
	simd_float4x4 place = matrix_identity_float4x4;
	place.columns[3] = simd_make_float4(x, y, z, 1);
	return place;
}

// One of the sizes and speeds a camera can have.
@interface ARVideoFormat : NSObject
@property(nonatomic) CGSize imageResolution;
@property(nonatomic) NSInteger framesPerSecond;
@end
@implementation ARVideoFormat
+ (ARVideoFormat *)of:(CGSize)size every:(NSInteger)speed {
	ARVideoFormat *one = [[[ARVideoFormat alloc] init] autorelease];
	one.imageResolution = size;
	one.framesPerSecond = speed;
	return one;
}
@end

@interface ARWorldTrackingConfiguration : NSObject
@property(nonatomic) NSUInteger planeDetection;
@property(nonatomic) NSUInteger frameSemantics;
@property(nonatomic, retain) ARVideoFormat *videoFormat;
@end
@implementation ARWorldTrackingConfiguration
+ (BOOL)isSupported {
	return YES;
}
+ (BOOL)supportsFrameSemantics:(NSUInteger)what {
	return what == 3; // people, with their distance
}
+ (NSArray *)supportedVideoFormats {
	return @[ [ARVideoFormat of:CGSizeMake(1920, 1440) every:60], [ARVideoFormat of:CGSizeMake(1280, 720) every:30],
		[ARVideoFormat of:CGSizeMake(1920, 1440) every:30] ];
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
	// By itself a phone 1.2 m in front of the spot, looking down at it.
	float down = the_pitch;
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
// The same lens, in the points of a picture 1920 by 1440.
- (simd_float3x3)intrinsics {
	return simd_matrix(simd_make_float3(1.55f * 960, 0, 0), simd_make_float3(0, 1.55f * 960, 0),
			simd_make_float3(960 * (1 - 0.004f), 720 * (1 - 0.006f), 1));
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
- (CVPixelBufferRef)segmentationBuffer {
	return outlines_wanted == 3 ? the_outline : nullptr;
}
- (CVPixelBufferRef)estimatedDepthData {
	return outlines_wanted == 3 ? the_distance : nullptr;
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
	outlines_wanted = settings.frameSemantics;
	speed_wanted = settings.videoFormat == nil ? 0 : settings.videoFormat.framesPerSecond * (settings.videoFormat.imageResolution.width == 1920 ? 1 : -1);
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
	if (the_flats) {
		[all addObject:[self flat:at(the_shift.x, the_floor, the_shift.z - 1.2f) way:0 corners:30 wide:2.0f]];
		// A wall: its own "up" points out of it, into the room.
		simd_float4x4 wall = matrix_identity_float4x4;
		wall.columns[1] = simd_make_float4(0, 0, 1, 0);
		wall.columns[2] = simd_make_float4(0, -1, 0, 0);
		wall.columns[3] = simd_make_float4(the_shift.x, the_floor + 1.0f, the_shift.z - 3.0f, 1);
		[all addObject:[self flat:wall way:1 corners:4 wide:0.9f]];
	}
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
	if (!the_flats || query.target == 1 || query.direction.y > -0.01f) {
		return @[];
	}
	float far = (the_floor - query.origin.y) / query.direction.y;
	ARRaycastResult *hit = [[[ARRaycastResult alloc] init] autorelease];
	simd_float3 to = query.origin + query.direction * far;
	hit.worldTransform = at(to.x, to.y, to.z);
	return far > 0 ? @[ hit ] : @[];
}
@end
