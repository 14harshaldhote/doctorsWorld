// Only read by the compiler, with Apple's own iPhone headers (1.40.0):
// addons/dw_table/table_ios.cpp asks for these by name and by number, and
// a wrong one would be a silent nothing on a phone.
//
//   xcrun -sdk iphoneos clang -fsyntax-only -Werror -arch arm64 \
//     -miphoneos-version-min=15.0 tests/ios/sdk_check.m

#import <ARKit/ARKit.h>
#import <CoreML/CoreML.h>

_Static_assert(ARFrameSemanticPersonSegmentationWithDepth == 3, "WITH_OUTLINES");
_Static_assert(ARSegmentationClassNone == 0 && ARSegmentationClassPerson == 255, "nobody, somebody");

static BOOL outlines(void) {
	return [ARWorldTrackingConfiguration supportsFrameSemantics:ARFrameSemanticPersonSegmentationWithDepth];
}

static size_t looked_at(ARFrame *frame, ARWorldTrackingConfiguration *settings) {
	settings.frameSemantics = outlines() ? ARFrameSemanticPersonSegmentationWithDepth : ARFrameSemanticNone;
	CVPixelBufferRef who = frame.segmentationBuffer;
	CVPixelBufferRef how_far = frame.estimatedDepthData;
	return CVPixelBufferGetWidth(who) + CVPixelBufferGetWidth(how_far);
}

size_t (*const used)(ARFrame *, ARWorldTrackingConfiguration *) = looked_at;

// How near everything is (1.44.0), on iOS 17 and later.
static size_t asked(CVPixelBufferRef picture, NSURL *where, ARFrame *frame) {
	if (@available(iOS 17.0, *)) {
		_Static_assert(MLComputeUnitsCPUAndNeuralEngine == 3, "setComputeUnits:");
		MLModelConfiguration *settings = [[MLModelConfiguration alloc] init];
		settings.computeUnits = MLComputeUnitsCPUAndNeuralEngine;
		MLModel *brain = [MLModel modelWithContentsOfURL:where configuration:settings error:nil];
		MLFeatureValue *value = [MLFeatureValue featureValueWithPixelBuffer:picture];
		MLDictionaryFeatureProvider *given = [[MLDictionaryFeatureProvider alloc] initWithDictionary:@{@"image" : value} error:nil];
		id<MLFeatureProvider> answer = [brain predictionFromFeatures:given error:nil];
		simd_float3x3 lens = frame.camera.intrinsics;
		return CVPixelBufferGetWidth([answer featureValueForName:@"depth"].imageBufferValue) + (size_t)lens.columns[0].x;
	}
	return 0;
}

size_t (*const asks)(CVPixelBufferRef, NSURL *, ARFrame *) = asked;
