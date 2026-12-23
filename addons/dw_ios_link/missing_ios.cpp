// Doctors World, two functions Godot's iOS library forgot to bring.
//
// libgodot.a in Godot 4.7.2's iOS template has parts of SDL that ask
// SDL_IsIPad() and SDL_IsAppleTV(), and no part that answers. Whether Xcode
// minds depends on how it links: with dead code stripped nothing that asks is
// left, and otherwise the build stops at "Undefined symbol: _SDL_IsIPad".
//
// Added to the exported Xcode project's generated C++ file by
// addons/dw_ios_link/export_plugin.gd, so that every export has them. They
// are weak: the day Godot brings its own, those are used instead.

#include <objc/message.h>
#include <objc/objc.h>
#include <objc/runtime.h>

namespace dw_ios_link {

// UIUserInterfaceIdiom: 0 a phone, 1 an iPad, 2 an Apple TV.
static long idiom() {
	id device_class = (id)objc_getClass("UIDevice");
	if (device_class == nullptr) {
		return 0;
	}
	id device = ((id(*)(id, SEL))objc_msgSend)(device_class, sel_registerName("currentDevice"));
	return device == nullptr ? 0 : ((long (*)(id, SEL))objc_msgSend)(device, sel_registerName("userInterfaceIdiom"));
}

} // namespace dw_ios_link

extern "C" {

__attribute__((weak, used, visibility("default"))) bool SDL_IsIPad(void) {
	return dw_ios_link::idiom() == 1;
}

__attribute__((weak, used, visibility("default"))) bool SDL_IsAppleTV(void) {
	return dw_ios_link::idiom() == 2;
}

}
