// Doctors World feel, iOS side: what the hand holding the phone feels.
//
// Added to the exported Xcode project's generated C++ file by
// addons/dw_feel/export_plugin.gd. The game (Feel in game/core/feel.gd)
// decides what everything feels like; this plays it on the phone's haptic
// engine (Core Haptics). A phone that has the engine but won't give it to us
// gets UIKit's simple taps. An iPad has nothing to move and gets nothing.
//
// The game and this code share two environment variables, both used on the
// main thread only:
//
//   DW_FEEL        written by the game, read here after every round of the
//                  main thread, so within the picture it was written in:
//                    DW1 NUMBER ORDER;NUMBER ORDER;...
//                  Numbers only go up. The newest few orders are all there,
//                  and those that are new are carried out. An ORDER is
//                    play AT,FOR,HARD,CRISP AT,FOR,HARD,CRISP ...
//                         AT and FOR are milliseconds; FOR 0 is one knock.
//                         HARD and CRISP are 0 to 100.
//                    hold HARD CRISP   something under the finger, until
//                         the next hold, or for KEEP_HOLDING without one
//                    rest              nothing held any more
//                    sleep             the player turned it off
//   DW_FEEL_STATE  written here: "none" (nothing to move), or "engine" or
//                  "taps", how many were played and how many went wrong.
//
// It is plain C++ (the generated file is not Objective-C), so it talks to
// Core Haptics through the Objective-C runtime.

#include <CoreFoundation/CoreFoundation.h>
#include <dispatch/dispatch.h>
#include <objc/message.h>
#include <objc/objc.h>
#include <objc/runtime.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <string>

extern "C" {
extern id const CHHapticEventTypeHapticTransient;
extern id const CHHapticEventTypeHapticContinuous;
extern id const CHHapticEventParameterIDHapticIntensity;
extern id const CHHapticEventParameterIDHapticSharpness;
extern id const CHHapticDynamicParameterIDHapticIntensityControl;
extern id const CHHapticDynamicParameterIDHapticSharpnessControl;
void *objc_autoreleasePoolPush(void);
void objc_autoreleasePoolPop(void *pool);
}

namespace dw_feel {

static const int MOST = 32; // Beats in one play.
static const double KEEP_HOLDING = 0.3; // Seconds, if the game says nothing more.
static const double LONGEST_HOLD = 25.0; // Core Haptics stops at 30.

struct Beat {
	double at; // seconds
	double lasts; // 0 for one knock
	float hard;
	float crisp;
};

// Everything about the engine happens on one queue of its own: starting it
// can take a moment, and the main thread draws the game.
static dispatch_queue_t hands = nullptr;
static id engine = nullptr;
static bool running = false;
static bool asleep = false;
static bool complained = false;
static id holding = nullptr;
static double held_since = 0.0;
static double held_until = 0.0;
static long played = 0;
static long failed = 0;

// Main thread only.
static bool able = false;
static long last_number = 0;
static std::string last_order;

static double seconds() {
	struct timespec now;
	clock_gettime(CLOCK_MONOTONIC, &now);
	return (double)now.tv_sec + (double)now.tv_nsec / 1e9;
}

static id class_named(const char *name) {
	return (id)objc_getClass(name);
}

static SEL selector(const char *name) {
	return sel_registerName(name);
}

static id message(id target, const char *name) {
	return ((id(*)(id, SEL))objc_msgSend)(target, selector(name));
}

static void message_yes(id target, const char *name) {
	((void (*)(id, SEL, BOOL))objc_msgSend)(target, selector(name), YES);
}

static bool responds(id target, const char *name) {
	return target != nullptr && ((BOOL(*)(id, SEL, SEL))objc_msgSend)(target, selector("respondsToSelector:"), selector(name));
}

static void tell(const char *how) {
	long good = played, bad = failed;
	dispatch_async(dispatch_get_main_queue(), ^{
		char text[64];
		snprintf(text, sizeof(text), "%s %ld %ld", how, good, bad);
		setenv("DW_FEEL_STATE", text, 1);
	});
}

// Said once: a phone that has a reason to refuse has it every time.
static void went_wrong(const char *what, id error) {
	failed++;
	if (complained) {
		return;
	}
	complained = true;
	id words = error != nullptr ? message(error, "localizedDescription") : nullptr;
	const char *text = words != nullptr ? ((const char *(*)(id, SEL))objc_msgSend)(words, selector("UTF8String")) : nullptr;
	fprintf(stderr, "Doctors World feel: %s: %s\n", what, text != nullptr ? text : "no reason given");
}

// --- Core Haptics (on the queue "hands") -------------------------------------------

static void let_go() {
	if (holding != nullptr) {
		((BOOL(*)(id, SEL, double, id *))objc_msgSend)(holding, selector("stopAtTime:error:"), 0.0, nullptr);
		message(holding, "release");
		holding = nullptr;
	}
}

static bool make_engine() {
	id kind = class_named("CHHapticEngine");
	if (kind == nullptr) {
		return false;
	}
	id error = nullptr;
	id made = ((id(*)(id, SEL, id *))objc_msgSend)(message(kind, "alloc"), selector("initAndReturnError:"), &error);
	if (made == nullptr) {
		went_wrong("no engine", error);
		return false;
	}
	engine = made;
	// Nothing to hear from it, so it leaves the game's sound alone, and it
	// lies down by itself when nothing is felt for a while.
	if (responds(engine, "setPlaysHapticsOnly:")) {
		message_yes(engine, "setPlaysHapticsOnly:");
	}
	if (responds(engine, "setAutoShutdownEnabled:")) {
		message_yes(engine, "setAutoShutdownEnabled:");
	}
	// A call, the lock screen or another app stops it. It is started again
	// for whatever is felt next.
	((void (*)(id, SEL, void (^)(long)))objc_msgSend)(engine, selector("setStoppedHandler:"), ^(long) {
		dispatch_async(hands, ^{
			running = false;
			let_go();
		});
	});
	((void (*)(id, SEL, void (^)(void)))objc_msgSend)(engine, selector("setResetHandler:"), ^{
		dispatch_async(hands, ^{
			running = false;
			let_go();
		});
	});
	return true;
}

static bool wake() {
	if (engine == nullptr && !make_engine()) {
		return false;
	}
	if (!running) {
		id error = nullptr;
		running = ((BOOL(*)(id, SEL, id *))objc_msgSend)(engine, selector("startAndReturnError:"), &error);
		if (!running) {
			went_wrong("the engine doesn't start", error);
		}
	}
	return running;
}

static id value_of(id which, float value) {
	return message(((id(*)(id, SEL, id, float))objc_msgSend)(message(class_named("CHHapticEventParameter"), "alloc"),
						   selector("initWithParameterID:value:"), which, value),
			"autorelease");
}

static id array_of(id *things, unsigned long count) {
	return ((id(*)(id, SEL, id *, unsigned long))objc_msgSend)(class_named("NSArray"), selector("arrayWithObjects:count:"), things, count);
}

static id dial(id which, float value) {
	return message(((id(*)(id, SEL, id, float, double))objc_msgSend)(message(class_named("CHHapticDynamicParameter"), "alloc"),
						   selector("initWithParameterID:value:relativeTime:"), which, value, 0.0),
			"autorelease");
}

static id player_for(const Beat *beats, int count, id dials, id *error) {
	id events[MOST];
	for (int index = 0; index < count; index++) {
		const Beat &beat = beats[index];
		id how[2] = { value_of(CHHapticEventParameterIDHapticIntensity, beat.hard),
			value_of(CHHapticEventParameterIDHapticSharpness, beat.crisp) };
		id made = message(class_named("CHHapticEvent"), "alloc");
		if (beat.lasts > 0.0) {
			made = ((id(*)(id, SEL, id, id, double, double))objc_msgSend)(made,
					selector("initWithEventType:parameters:relativeTime:duration:"), CHHapticEventTypeHapticContinuous,
					array_of(how, 2), beat.at, beat.lasts);
		} else {
			made = ((id(*)(id, SEL, id, id, double))objc_msgSend)(made, selector("initWithEventType:parameters:relativeTime:"),
					CHHapticEventTypeHapticTransient, array_of(how, 2), beat.at);
		}
		events[index] = message(made, "autorelease");
	}
	id pattern = ((id(*)(id, SEL, id, id, id *))objc_msgSend)(message(class_named("CHHapticPattern"), "alloc"),
			selector("initWithEvents:parameters:error:"), array_of(events, (unsigned long)count), dials, error);
	if (pattern == nullptr) {
		return nullptr;
	}
	message(pattern, "autorelease");
	return ((id(*)(id, SEL, id, id *))objc_msgSend)(engine, selector("createPlayerWithPattern:error:"), pattern, error);
}

static bool start(id player, id *error) {
	return player != nullptr && ((BOOL(*)(id, SEL, double, id *))objc_msgSend)(player, selector("startAtTime:error:"), 0.0, error);
}

// Without the engine: UIKit's taps, for the knocks and the start of whatever
// lasts. No finer than that, and better than nothing.
static void tap_instead(const Beat *beats, int count) {
	for (int index = 0; index < count && index < 4; index++) {
		Beat beat = beats[index];
		dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(beat.at * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
			// Soft and dull, hard and crisp, or something between.
			long style = beat.crisp < 0.3f ? 3 : beat.crisp > 0.75f ? 4 : 1;
			id made = ((id(*)(id, SEL, long))objc_msgSend)(message(class_named("UIImpactFeedbackGenerator"), "alloc"),
					selector("initWithStyle:"), style);
			if (made != nullptr) {
				((void (*)(id, SEL, double))objc_msgSend)(made, selector("impactOccurredWithIntensity:"), (double)beat.hard);
				message(made, "autorelease");
			}
		});
	}
}

static void play(const Beat *beats, int count) {
	id error = nullptr;
	for (int attempt = 0; attempt < 2; attempt++) {
		if (!wake()) {
			break;
		}
		if (start(player_for(beats, count, array_of(nullptr, 0), &error), &error)) {
			played++;
			tell("engine");
			return;
		}
		// It went to sleep without telling: once more from the start.
		running = false;
	}
	went_wrong("not played", error);
	tap_instead(beats, count);
	played++;
	tell("taps");
}

static void hold(float hard, float crisp) {
	double now = seconds();
	if (holding != nullptr && now - held_since > LONGEST_HOLD) {
		let_go();
	}
	if (!wake()) {
		return;
	}
	id both[2] = { dial(CHHapticDynamicParameterIDHapticIntensityControl, hard),
		dial(CHHapticDynamicParameterIDHapticSharpnessControl, crisp) };
	id dials = array_of(both, 2);
	if (holding == nullptr) {
		// As hard as it gets and quite dull, and then turned down and up.
		Beat all = { 0.0, 30.0, 1.0f, 0.0f };
		id error = nullptr;
		id player = player_for(&all, 1, dials, &error);
		if (player == nullptr) {
			went_wrong("nothing to hold", error);
			running = false;
			return;
		}
		holding = message(player, "retain");
		if (!start(holding, &error)) {
			went_wrong("nothing held", error);
			let_go();
			running = false;
			return;
		}
		held_since = now;
		played++;
		tell("engine");
	} else {
		((BOOL(*)(id, SEL, id, double, id *))objc_msgSend)(holding, selector("sendParameters:atTime:error:"), dials, 0.0, nullptr);
	}
	held_until = now + KEEP_HOLDING;
	dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)((KEEP_HOLDING + 0.02) * NSEC_PER_SEC)), hands, ^{
		if (seconds() >= held_until) {
			let_go();
		}
	});
}

static void sleep_now() {
	let_go();
	asleep = true;
	if (engine != nullptr && running) {
		running = false;
		((void (*)(id, SEL, void (^)(id)))objc_msgSend)(engine, selector("stopWithCompletionHandler:"), nullptr);
	}
}

// --- The game's orders (on the main thread) ------------------------------------------

static void obey(const char *order) {
	Beat beats[MOST];
	int count = 0;
	int hard = 0, crisp = 0;
	const char *rest = nullptr;
	if (strncmp(order, "play ", 5) == 0) {
		rest = order + 5;
		int at = 0, lasts = 0, used = 0;
		while (count < MOST && sscanf(rest, " %d,%d,%d,%d%n", &at, &lasts, &hard, &crisp, &used) == 4) {
			beats[count++] = { at / 1000.0, lasts / 1000.0, hard / 100.0f, crisp / 100.0f };
			rest += used;
		}
		if (count == 0) {
			return;
		}
		Beat *kept = (Beat *)malloc(sizeof(Beat) * (size_t)count);
		memcpy(kept, beats, sizeof(Beat) * (size_t)count);
		dispatch_async(hands, ^{
			void *pool = objc_autoreleasePoolPush();
			asleep = false;
			play(kept, count);
			free(kept);
			objc_autoreleasePoolPop(pool);
		});
	} else if (sscanf(order, "hold %d %d", &hard, &crisp) == 2) {
		float how_hard = hard / 100.0f, how_crisp = crisp / 100.0f;
		dispatch_async(hands, ^{
			void *pool = objc_autoreleasePoolPush();
			asleep = false;
			hold(how_hard, how_crisp);
			objc_autoreleasePoolPop(pool);
		});
	} else if (strncmp(order, "rest", 4) == 0) {
		dispatch_async(hands, ^{
			let_go();
		});
	} else if (strncmp(order, "sleep", 5) == 0) {
		dispatch_async(hands, ^{
			sleep_now();
		});
	}
}

static void listen() {
	const char *raw = getenv("DW_FEEL");
	if (raw == nullptr || last_order == raw) {
		return;
	}
	last_order = raw;
	if (!able || last_order.compare(0, 4, "DW1 ") != 0) {
		return;
	}
	size_t from = 4;
	while (from < last_order.size()) {
		size_t to = last_order.find(';', from);
		if (to == std::string::npos) {
			to = last_order.size();
		}
		std::string one = last_order.substr(from, to - from);
		from = to + 1;
		long number = 0;
		int used = 0;
		if (sscanf(one.c_str(), "%ld %n", &number, &used) >= 1 && number > last_number) {
			last_number = number;
			obey(one.c_str() + used);
		}
	}
}

static bool can_feel() {
	id kind = class_named("CHHapticEngine");
	if (kind == nullptr) {
		return false;
	}
	id what = message(kind, "capabilitiesForHardware");
	return what != nullptr && ((BOOL(*)(id, SEL))objc_msgSend)(what, selector("supportsHaptics"));
}

// Ready before the first touch, and again whenever the player comes back.
static void get_ready() {
	dispatch_async(hands, ^{
		if (!asleep) {
			void *pool = objc_autoreleasePoolPush();
			wake();
			objc_autoreleasePoolPop(pool);
		}
	});
}

__attribute__((constructor)) static void begin() {
	dispatch_async(dispatch_get_main_queue(), ^{
		able = can_feel();
		if (!able) {
			setenv("DW_FEEL_STATE", "none", 1);
			return;
		}
		setenv("DW_FEEL_STATE", "engine 0 0", 1);
		hands = dispatch_queue_create("dw_feel.hands",
				dispatch_queue_attr_make_with_qos_class(DISPATCH_QUEUE_SERIAL, QOS_CLASS_USER_INTERACTIVE, 0));
		get_ready();
		CFNotificationCenterAddObserver(CFNotificationCenterGetLocalCenter(), &last_number,
				[](CFNotificationCenterRef, void *, CFNotificationName, const void *, CFDictionaryRef) { get_ready(); },
				CFSTR("UIApplicationDidBecomeActiveNotification"), nullptr, CFNotificationSuspensionBehaviorDeliverImmediately);
		// Just before the main thread waits for its next picture: the game has
		// said what it wanted to say in this one.
		CFRunLoopObserverRef observer = CFRunLoopObserverCreateWithHandler(nullptr, kCFRunLoopBeforeWaiting, true, 0,
				^(CFRunLoopObserverRef, CFRunLoopActivity) {
					listen();
				});
		CFRunLoopAddObserver(CFRunLoopGetMain(), observer, kCFRunLoopCommonModes);
		CFRelease(observer);
	});
}

} // namespace dw_feel
