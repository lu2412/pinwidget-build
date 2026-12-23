// Makes every widget in this extension transparent: no panel, only its content on the wallpaper.
// This holds in the Default and Dark icon styles. In Clear and Tinted the Home Screen draws its own
// glass behind every widget from the phone's setting alone, without asking the widget, so it can't
// be turned off here. Don't add containerBackgroundRemovable(false): the glass stays, and the widget
// loses its Clear/Tinted (accented) support.
//
// v3.46: the main app can pick a solid widget background colour (Library.background in the
// App Group). When one is set the descriptor must say opaque (0), otherwise the system keeps
// the transparent glass and containerBackground never shows (v3.45 on-device: colour picked,
// widget stayed transparent blur). No colour picked = transparent (1) as before. The views
// also paint the colour full-bleed as a backstop, since the system may cache the descriptor.
//
// WidgetKit describes each widget to the system with a CHSWidgetDescriptor. The descriptor
// has a background style that Apple uses for its own widgets but has no public API for:
//   0 = opaque, 1 = transparent (clear), 2 = blur.
// We set it at the moment the descriptor is encoded to be sent to the system, which covers
// every path WidgetKit uses. If Apple ever renames these, nothing here runs and the widget
// simply falls back to the standard background. Private API: fine for your own phone, not
// for the App Store.

#import <Foundation/Foundation.h>
#import <objc/runtime.h>

static void (*originalEncode)(id, SEL, NSCoder *);

static BOOL setRaw(id object, const char *name, const void *value, size_t size) {
    Ivar ivar = class_getInstanceVariable(object_getClass(object), name);
    if (!ivar) return NO;
    memcpy((uint8_t *)(__bridge void *)object + ivar_getOffset(ivar), value, size);
    return YES;
}

/// YES when the main app saved a solid background colour in the shared library.
static BOOL hasSolidBackground(void) {
    NSString *group = NSBundle.mainBundle.infoDictionary[@"PlainGroup"];
    if (![group isKindOfClass:NSString.class] || group.length == 0) return NO;
    NSUserDefaults *defaults = [[NSUserDefaults alloc] initWithSuiteName:group];
    NSData *data = [defaults dataForKey:@"library"];
    if (!data) return NO;
    NSDictionary *library = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
    NSString *background = [library isKindOfClass:NSDictionary.class] ? library[@"background"] : nil;
    return [background isKindOfClass:NSString.class] && background.length > 0;
}

static void transparentEncode(id self, SEL _cmd, NSCoder *coder) {
    int64_t style = hasSolidBackground() ? 0 : 1;
    BOOL styled = setRaw(self, "_preferredBackgroundStyle", &style, sizeof style);
    if (!styled) NSLog(@"[Plain] transparent style unavailable");
    originalEncode(self, _cmd, coder);
}

__attribute__((constructor)) static void installTransparentStyle(void) {
    Class descriptor = objc_getClass("CHSWidgetDescriptor");
    Method encode = descriptor ? class_getInstanceMethod(descriptor, @selector(encodeWithCoder:)) : NULL;
    if (!encode) { NSLog(@"[Plain] transparent style unavailable: no descriptor class"); return; }
    originalEncode = (void (*)(id, SEL, NSCoder *))method_getImplementation(encode);
    method_setImplementation(encode, (IMP)transparentEncode);
}
