// Only read by the compiler, with Apple's own iPhone headers (1.40.0):
// addons/dw_table/table_ios.cpp asks for these by name and by number, and
// a wrong one would be a silent nothing on a phone.
//
//   xcrun -sdk iphoneos clang -fsyntax-only -Werror -arch arm64 \
//     -miphoneos-version-min=15.0 tests/ios/sdk_check.m

#import <ARKit/ARKit.h>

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
