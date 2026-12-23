// Runs addons/dw_feel/feel_ios.cpp on a Mac, without a phone (1.38.1).
//
// A Mac has Core Haptics, but nothing to move, so the engine is a pretend
// one that writes down what it is asked to play. The patterns and their
// beats are Apple's own, which refuse what a phone would refuse.
//
//   clang++ -std=c++17 -fblocks -fno-objc-arc -Dobjc_getClass=dw_class -o feel \
//     tests/ios/feel_bridge_test.mm addons/dw_feel/feel_ios.cpp \
//     -framework Foundation -framework CoreHaptics
//   ./feel

#import <CoreHaptics/CoreHaptics.h>
#import <Foundation/Foundation.h>

#include <math.h>
#include <string>
#include <vector>

static NSMutableArray *said; // What the engine was asked, in order.
static int refuse = 0; // The next few starts go wrong.
static void (^stopped)(long) = nil;

static void write_down(NSString *what) {
	@synchronized(said) {
		[said addObject:what];
	}
}

@interface PretendPlayer : NSObject {
@public
	BOOL lasts;
}
@end
@implementation PretendPlayer
- (BOOL)startAtTime:(NSTimeInterval)time error:(NSError **)error {
	write_down(lasts ? @"hold" : @"start");
	return YES;
}
- (BOOL)stopAtTime:(NSTimeInterval)time error:(NSError **)error {
	write_down(@"let go");
	return YES;
}
- (BOOL)sendParameters:(NSArray<CHHapticDynamicParameter *> *)dials atTime:(NSTimeInterval)time error:(NSError **)error {
	write_down([NSString stringWithFormat:@"turn %.2f %.2f", dials[0].value, dials[1].value]);
	return YES;
}
@end

@interface PretendHardware : NSObject
@property(nonatomic, readonly) BOOL supportsHaptics;
@end
@implementation PretendHardware
- (BOOL)supportsHaptics {
	return YES;
}
@end

@interface PretendEngine : NSObject
@property(nonatomic) BOOL playsHapticsOnly;
@property(nonatomic, getter=isAutoShutdownEnabled) BOOL autoShutdownEnabled;
@property(nonatomic, copy) void (^stoppedHandler)(long);
@property(nonatomic, copy) void (^resetHandler)(void);
@end
@implementation PretendEngine
+ (id)capabilitiesForHardware {
	return [[[PretendHardware alloc] init] autorelease];
}
- (instancetype)initAndReturnError:(NSError **)error {
	return [super init];
}
- (void)setStoppedHandler:(void (^)(long))handler {
	stopped = [handler copy];
}
- (BOOL)startAndReturnError:(NSError **)error {
	if (refuse > 0) {
		refuse--;
		*error = [NSError errorWithDomain:@"pretend" code:1 userInfo:@{NSLocalizedDescriptionKey : @"busy"}];
		write_down(@"refused");
		return NO;
	}
	write_down([NSString stringWithFormat:@"awake%s", self.playsHapticsOnly && self.autoShutdownEnabled ? "" : " (not set up)"]);
	return YES;
}
- (void)stopWithCompletionHandler:(void (^)(NSError *))handler {
	write_down(@"asleep");
}
- (id)createPlayerWithPattern:(CHHapticPattern *)pattern error:(NSError **)error {
	NSDictionary *all = [pattern exportDictionaryAndReturnError:error];
	NSMutableString *text = [NSMutableString stringWithFormat:@"pattern %.2f", pattern.duration];
	for (NSDictionary *one in all[CHHapticPatternKeyPattern]) {
		NSDictionary *beat = one[CHHapticPatternKeyEvent];
		if (beat == nil) {
			continue;
		}
		double hard = 0.0, crisp = 0.0;
		for (NSDictionary *value in beat[CHHapticPatternKeyEventParameters]) {
			double amount = [value[CHHapticPatternKeyParameterValue] doubleValue];
			if ([value[CHHapticPatternKeyParameterID] isEqual:CHHapticEventParameterIDHapticIntensity]) {
				hard = amount;
			} else {
				crisp = amount;
			}
		}
		[text appendFormat:@" %@ %.2f %.2f %.2f %.2f", [beat[CHHapticPatternKeyEventType] isEqual:CHHapticEventTypeHapticTransient] ? @"knock" : @"buzz",
				[beat[CHHapticPatternKeyTime] doubleValue], [beat[CHHapticPatternKeyEventDuration] doubleValue], hard, crisp];
	}
	write_down(text);
	PretendPlayer *player = [[[PretendPlayer alloc] init] autorelease];
	player->lasts = pattern.duration > 20.0;
	return player;
}
@end

extern "C" id dw_class(const char *name) {
	return strcmp(name, "CHHapticEngine") == 0 ? (id)[PretendEngine class] : (id)NSClassFromString(@(name));
}

// --- The test -------------------------------------------------------------------

static int wrong = 0;

static void expect(const char *what, NSArray *wanted) {
	NSArray *got;
	@synchronized(said) {
		got = [[said copy] autorelease];
		[said removeAllObjects];
	}
	bool good = [got isEqualToArray:wanted];
	printf("%s  %s\n", good ? "ok   " : "WRONG", what);
	if (!good) {
		printf("       got    %s\n       wanted %s\n", [[got componentsJoinedByString:@" | "] UTF8String],
				[[wanted componentsJoinedByString:@" | "] UTF8String]);
		wrong++;
	}
}

static void let_it_run(double seconds) {
	// Something for the main thread to do, as a game has 60 times a second.
	NSDate *until = [NSDate dateWithTimeIntervalSinceNow:seconds];
	while ([until timeIntervalSinceNow] > 0) {
		CFRunLoopRunInMode(kCFRunLoopDefaultMode, 0.01, false);
	}
}

static void order(const char *text, double wait = 0.12) {
	setenv("DW_FEEL", text, 1);
	let_it_run(wait);
}

static void state(const char *what, const char *wanted) {
	const char *now = getenv("DW_FEEL_STATE");
	bool good = now != nullptr && strcmp(now, wanted) == 0;
	printf("%s  %s  (%s)\n", good ? "ok   " : "WRONG", what, now != nullptr ? now : "nothing");
	wrong += good ? 0 : 1;
}

int main() {
	@autoreleasepool {
		said = [[NSMutableArray alloc] init];
		let_it_run(0.3);
		expect("ready before the first touch", @[ @"awake" ]);
		state("and it says so", "engine 0 0");

		order("DW1 1 play 0,0,65,80");
		expect("one knock", @[ @"pattern 0.00 knock 0.00 0.00 0.65 0.80", @"start" ]);
		order("DW1 1 play 0,0,65,80;2 play 0,0,100,100 0,130,100,50");
		expect("only what is new, and a shock", @[ @"pattern 0.13 knock 0.00 0.00 1.00 1.00 buzz 0.00 0.13 1.00 0.50", @"start" ]);
		state("two were played", "engine 2 0");

		order("DW1 3 hold 30 35", 0.05);
		order("DW1 3 hold 30 35;4 hold 45 35", 0.05);
		order("DW1 3 hold 30 35;4 hold 45 35;5 rest", 0.05);
		expect("a blade: held, harder, let go",
				@[ @"pattern 30.00 buzz 0.00 30.00 1.00 0.00", @"hold", @"turn 0.45 0.35", @"let go" ]);
		order("DW1 6 hold 30 35", 0.6);
		expect("the game went quiet: it lets go by itself", @[ @"pattern 30.00 buzz 0.00 30.00 1.00 0.00", @"hold", @"let go" ]);

		stopped(1);
		let_it_run(0.05);
		order("DW1 7 play 0,0,50,50");
		expect("after a phone call it starts again", @[ @"awake", @"pattern 0.00 knock 0.00 0.00 0.50 0.50", @"start" ]);

		stopped(1);
		refuse = 5;
		let_it_run(0.05);
		order("DW1 8 play 0,0,50,50");
		expect("an engine that won't start is no trouble", @[ @"refused" ]);
		state("and it is counted", "taps 6 2");
		refuse = 0;
		order("DW1 9 sleep");
		order("DW1 9 sleep;10 play 0,0,50,50");
		expect("turned off, and on again", @[ @"awake", @"pattern 0.00 knock 0.00 0.00 0.50 0.50", @"start" ]);
		order("DW1 11 sleep");
		expect("and off", @[ @"asleep" ]);
		order("nonsense");
		order("DW1 12 play;13 play x,y;14 hold;15 dance");
		expect("nonsense is nothing", @[]);
	}
	printf(wrong == 0 ? "All good.\n" : "%d wrong.\n", wrong);
	return wrong == 0 ? 0 : 1;
}
