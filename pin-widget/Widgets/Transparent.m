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

/// 选了纯色时把 descriptor 上「背景可移除 / 支持 accented」类布尔关掉：
/// 桌面 Clear/Tinted 样式走 accented 渲染，containerBackground 被系统换成
/// 玻璃、内容染白，光改 preferredBackgroundStyle 不够（v3.46 实证预览变橙
/// 桌面没变）。ivar 名不写死，运行时扫名字带 removable/accented 的布尔位，
/// 找不到就什么都不做，靠视图层 fullColor 图片垫底。没选色时恢复原样，
/// 透明玻璃照旧。
static void setAccentedFlags(id object, BOOL solid) {
    unsigned int count = 0;
    Ivar *ivars = class_copyIvarList(object_getClass(object), &count);
    for (unsigned int i = 0; i < count; i++) {
        const char *name = ivar_getName(ivars[i]);
        const char *type = ivar_getTypeEncoding(ivars[i]);
        if (!name || !type || (type[0] != 'B' && type[0] != 'c')) continue;
        NSString *key = [NSString stringWithUTF8String:name].lowercaseString;
        if ([key containsString:@"emovable"] || [key containsString:@"ccented"]) {
            BOOL value = !solid;
            memcpy((uint8_t *)(__bridge void *)object + ivar_getOffset(ivars[i]),
                   &value, sizeof value);
        }
    }
    free(ivars);
}

static void transparentEncode(id self, SEL _cmd, NSCoder *coder) {
    BOOL solid = hasSolidBackground();
    int64_t style = solid ? 0 : 1;
    BOOL styled = setRaw(self, "_preferredBackgroundStyle", &style, sizeof style);
    if (!styled) NSLog(@"[Plain] transparent style unavailable");
    setAccentedFlags(self, solid);
    originalEncode(self, _cmd, coder);
}

__attribute__((constructor)) static void installTransparentStyle(void) {
    Class descriptor = objc_getClass("CHSWidgetDescriptor");
    Method encode = descriptor ? class_getInstanceMethod(descriptor, @selector(encodeWithCoder:)) : NULL;
    if (!encode) { NSLog(@"[Plain] transparent style unavailable: no descriptor class"); return; }
    originalEncode = (void (*)(id, SEL, NSCoder *))method_getImplementation(encode);
    method_setImplementation(encode, (IMP)transparentEncode);
}
