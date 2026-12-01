// PolnochTheme — палитра «Полночь» для Spotify (только внешний вид).
// Чёрный и светло-чёрный фон с фиолетовым оттенком, нежно-фиолетовый вместо зелёного,
// фиолетово-серый вторичный текст.
//
// Отдельный dylib: не зависит от кода EeveeSpotify и работает с любым Spotify.
// Цвета Spotify — токены, которые создаются через UIColor(red:green:blue:alpha:),
// поэтому главный перехват — в момент рождения цвета. Остальные хуки добирают слои,
// градиенты и анимации. Расчёт цвета — чистая математика без UIKit: слои красятся
// и из фоновых потоков.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <stdatomic.h>
#import "Palette.h"

typedef struct { CGFloat r, g, b; } PNRGB;
static PNRGB pnBlack, pnLightBlack, pnRaised, pnAccent, pnSoft, pnMuted;
static CGColorSpaceRef pnRGBSpace;
static atomic_long pnBirthHits, pnLayerHits, pnViewHits;

static PNRGB PNFromHex(uint32_t h) {
    return (PNRGB){ ((h >> 16) & 0xFF) / 255.0, ((h >> 8) & 0xFF) / 255.0, (h & 0xFF) / 255.0 };
}

// Решает, во что перекрасить цвет. YES — заменить на *out, NO — оставить как есть.
static BOOL PNMapRGB(CGFloat r, CGFloat g, CGFloat b, CGFloat a, PNRGB *out) {
    if (a < 0.05) return NO;
    CGFloat mx = fmax(r, fmax(g, b)), mn = fmin(r, fmin(g, b));
    CGFloat v = mx, s = mx > 0 ? (mx - mn) / mx : 0, h = 0;
    if (mx - mn > 1e-6) {
        if (mx == r)      h = fmod((g - b) / (mx - mn), 6.0);
        else if (mx == g) h = (b - r) / (mx - mn) + 2.0;
        else              h = (r - g) / (mx - mn) + 4.0;
        h /= 6.0; if (h < 0) h += 1.0;
    }

    // Фирменный зелёный (#1DB954, #1ED760 и оттенки).
    if (h > 0.30 && h < 0.46 && s > 0.45 && v > 0.40) { *out = PN_GREEN_TARGET; return YES; }

    // Нейтральные серые: фоны и вторичный текст.
    if (s < 0.10) {
        if (a > 0.85) {
            if (v > 0.01 && v < 0.095) { *out = pnBlack; return YES; }  // #121212, #181818
            if (v >= 0.095 && v < 0.19) { *out = pnLightBlack; return YES; } // #1F1F1F … #2A2A2A
            if (v >= 0.19 && v < 0.31)  { *out = pnRaised; return YES; }     // #333 … #4D4D4D
        }
        if (v > 0.62 && v < 0.78) { *out = pnMuted; return YES; } // #A7A7A7, #B3B3B3
    }
    return NO;
}

static UIColor *PNMapUI(UIColor *c) {
    if (!c) return c;
    CGFloat r = 0, g = 0, b = 0, a = 0;
    if (![c getRed:&r green:&g blue:&b alpha:&a]) return c;
    PNRGB o;
    if (!PNMapRGB(r, g, b, a, &o)) return c;
    atomic_fetch_add_explicit(&pnViewHits, 1, memory_order_relaxed);
    return [UIColor colorWithRed:o.r green:o.g blue:o.b alpha:a];
}

// Возвращает новый CGColor (его надо отпустить) или NULL, если цвет не меняется.
static CGColorRef PNCopyMappedCG(CGColorRef c) {
    if (!c || CFGetTypeID(c) != CGColorGetTypeID()) return NULL;
    CGColorSpaceRef space = CGColorGetColorSpace(c);
    if (!space) return NULL;
    CGColorSpaceModel model = CGColorSpaceGetModel(space);
    size_t n = CGColorGetNumberOfComponents(c);
    const CGFloat *k = CGColorGetComponents(c);
    CGFloat r, g, b, a = CGColorGetAlpha(c);
    if (model == kCGColorSpaceModelMonochrome && n == 2) { r = g = b = k[0]; }
    else if (model == kCGColorSpaceModelRGB && n == 4) { r = k[0]; g = k[1]; b = k[2]; }
    else return NULL;
    PNRGB o;
    if (!PNMapRGB(r, g, b, a, &o)) return NULL;
    atomic_fetch_add_explicit(&pnLayerHits, 1, memory_order_relaxed);
    CGFloat comps[4] = { o.r, o.g, o.b, a };
    return CGColorCreate(pnRGBSpace, comps);
}

static id PNMapObject(id value) {
    if (!value || CFGetTypeID((__bridge CFTypeRef)value) != CGColorGetTypeID()) return value;
    CGColorRef m = PNCopyMappedCG((__bridge CGColorRef)value);
    return m ? (__bridge_transfer id)m : value;
}

#pragma mark - UIKit

%hook UIView
- (void)setBackgroundColor:(UIColor *)color { %orig(PNMapUI(color)); }
- (void)setTintColor:(UIColor *)color { %orig(PNMapUI(color)); }
%end

%hook UILabel
- (void)setTextColor:(UIColor *)color { %orig(PNMapUI(color)); }
%end

%hook UIButton
- (void)setTitleColor:(UIColor *)color forState:(UIControlState)state { %orig(PNMapUI(color), state); }
%end

#pragma mark - Слои, градиенты, анимации

#if PN_HOOK_LAYERS
%hook CALayer
- (void)setBackgroundColor:(CGColorRef)color {
    CGColorRef m = PNCopyMappedCG(color);
    %orig(m ?: color);
    if (m) CGColorRelease(m);
}
%end

%hook CAShapeLayer
- (void)setFillColor:(CGColorRef)color {
    CGColorRef m = PNCopyMappedCG(color);
    %orig(m ?: color);
    if (m) CGColorRelease(m);
}
- (void)setStrokeColor:(CGColorRef)color {
    CGColorRef m = PNCopyMappedCG(color);
    %orig(m ?: color);
    if (m) CGColorRelease(m);
}
%end

// Иначе шапки с градиентом упираются в старый #121212 и видна граница.
%hook CAGradientLayer
- (void)setColors:(NSArray *)colors {
    NSMutableArray *out = nil;
    for (NSUInteger i = 0; i < colors.count; i++) {
        id v = PNMapObject(colors[i]);
        if (v == colors[i]) continue;
        if (!out) out = [colors mutableCopy];
        out[i] = v;
    }
    %orig(out ?: colors);
}
%end

%hook CABasicAnimation
- (void)setFromValue:(id)value { %orig(PNMapObject(value)); }
- (void)setToValue:(id)value { %orig(PNMapObject(value)); }
%end
#endif

#pragma mark - Рождение цвета: UIColor(red:green:blue:alpha:)

// Так же, как в EeveeSpotify: через method_setImplementation, без Logos для init-метода.
static void PNInstallColorBirthHooks(void) {
    Method init = class_getInstanceMethod(UIColor.class, @selector(initWithRed:green:blue:alpha:));
    if (init) {
        UIColor *(*orig)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat) = (void *)method_getImplementation(init);
        method_setImplementation(init, imp_implementationWithBlock(^UIColor *(id self_, CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
            PNRGB o;
            if (PNMapRGB(r, g, b, a, &o)) {
                atomic_fetch_add_explicit(&pnBirthHits, 1, memory_order_relaxed);
                r = o.r; g = o.g; b = o.b;
            }
            return orig(self_, @selector(initWithRed:green:blue:alpha:), r, g, b, a);
        }));
    }
    Method make = class_getClassMethod(UIColor.class, @selector(colorWithRed:green:blue:alpha:));
    if (make) {
        UIColor *(*orig)(id, SEL, CGFloat, CGFloat, CGFloat, CGFloat) = (void *)method_getImplementation(make);
        method_setImplementation(make, imp_implementationWithBlock(^UIColor *(id self_, CGFloat r, CGFloat g, CGFloat b, CGFloat a) {
            PNRGB o;
            if (PNMapRGB(r, g, b, a, &o)) {
                atomic_fetch_add_explicit(&pnBirthHits, 1, memory_order_relaxed);
                r = o.r; g = o.g; b = o.b;
            }
            return orig(self_, @selector(colorWithRed:green:blue:alpha:), r, g, b, a);
        }));
    }
}

#pragma mark - Проверочная плашка

#if PN_DEBUG_BANNER
static void PNShowBanner(void) {
    UIWindow *win = nil;
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:UIWindowScene.class]) continue;
        for (UIWindow *w in ((UIWindowScene *)scene).windows) {
            if (w.isKeyWindow) { win = w; break; }
        }
        if (win) break;
    }
    if (!win) return;

    UILabel *label = [UILabel new];
    label.text = [NSString stringWithFormat:@"Полночь загружена · цвета %ld · слои %ld · вью %ld",
                  atomic_load(&pnBirthHits), atomic_load(&pnLayerHits), atomic_load(&pnViewHits)];
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    label.textColor = UIColor.whiteColor;
    label.textAlignment = NSTextAlignmentCenter;
    label.backgroundColor = [UIColor colorWithRed:pnAccent.r green:pnAccent.g blue:pnAccent.b alpha:1];
    label.layer.cornerRadius = 16;
    label.clipsToBounds = YES;

    CGFloat maxW = win.bounds.size.width - 32;
    CGFloat w = MIN(maxW, [label sizeThatFits:CGSizeMake(maxW, 32)].width + 32);
    label.frame = CGRectMake((win.bounds.size.width - w) / 2, win.safeAreaInsets.top + 8, w, 32);
    label.alpha = 0;
    [win addSubview:label];
    [UIView animateWithDuration:0.3 animations:^{ label.alpha = 1; } completion:^(BOOL done) {
        [UIView animateWithDuration:0.4 delay:5 options:0 animations:^{ label.alpha = 0; }
                         completion:^(BOOL gone) { [label removeFromSuperview]; }];
    }];
}
#endif

%ctor {
    pnRGBSpace   = CGColorSpaceCreateDeviceRGB();
    pnBlack      = PNFromHex(PN_COLOR_BLACK);
    pnLightBlack = PNFromHex(PN_COLOR_LIGHT_BLACK);
    pnRaised     = PNFromHex(PN_COLOR_RAISED);
    pnAccent     = PNFromHex(PN_COLOR_ACCENT);
    pnSoft       = PNFromHex(PN_COLOR_SOFT);
    pnMuted      = PNFromHex(PN_COLOR_MUTED);
    PNInstallColorBirthHooks();
    %init;
    NSLog(@"[PolnochTheme] loaded");

#if PN_DEBUG_BANNER
    [[NSNotificationCenter defaultCenter] addObserverForName:UIApplicationDidBecomeActiveNotification
                                                      object:nil
                                                       queue:NSOperationQueue.mainQueue
                                                  usingBlock:^(NSNotification *note) {
        static dispatch_once_t once;
        dispatch_once(&once, ^{
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                PNShowBanner();
            });
        });
    }];
#endif
}
