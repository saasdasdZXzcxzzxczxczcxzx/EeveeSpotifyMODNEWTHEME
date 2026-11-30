// PolnochTheme — палитра «Полночь» для Spotify (только внешний вид).
// Чёрный и светло-чёрный фон с фиолетовым оттенком, нежно-фиолетовый вместо зелёного,
// фиолетово-серый вторичный текст.
//
// Отдельный dylib: не зависит от кода EeveeSpotify и работает с любым Spotify.
// Хуки идут через ObjC runtime (генератор "internal"), CydiaSubstrate не нужен.
// Сам расчёт цвета — чистая математика без UIKit: слои красятся и из фоновых потоков.

#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import "Palette.h"

typedef struct { CGFloat r, g, b; } PNRGB;
static PNRGB pnBlack, pnLightBlack, pnRaised, pnAccent, pnSoft, pnMuted;
static CGColorSpaceRef pnRGBSpace;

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
            if (v < 0.095) { *out = pnBlack; return YES; }       // #000, #121212, #181818
            if (v < 0.19)  { *out = pnLightBlack; return YES; }  // #1F1F1F, #242424, #2A2A2A
            if (v < 0.31)  { *out = pnRaised; return YES; }      // #333, #3E3E3E, #4D4D4D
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
    return [UIColor colorWithRed:o.r green:o.g blue:o.b alpha:a];
}

#if PN_HOOK_LAYERS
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
    CGFloat comps[4] = { o.r, o.g, o.b, a };
    return CGColorCreate(pnRGBSpace, comps);
}
#endif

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

#if PN_HOOK_LAYERS
// Spotify часто красит слои напрямую, минуя UIView.
%hook CALayer
- (void)setBackgroundColor:(CGColorRef)color {
    CGColorRef mapped = PNCopyMappedCG(color);
    %orig(mapped ?: color);
    if (mapped) CGColorRelease(mapped);
}
%end

// Иконки и кнопки, нарисованные фигурами.
%hook CAShapeLayer
- (void)setFillColor:(CGColorRef)color {
    CGColorRef mapped = PNCopyMappedCG(color);
    %orig(mapped ?: color);
    if (mapped) CGColorRelease(mapped);
}
%end
#endif

%ctor {
    pnRGBSpace   = CGColorSpaceCreateDeviceRGB();
    pnBlack      = PNFromHex(PN_COLOR_BLACK);
    pnLightBlack = PNFromHex(PN_COLOR_LIGHT_BLACK);
    pnRaised     = PNFromHex(PN_COLOR_RAISED);
    pnAccent     = PNFromHex(PN_COLOR_ACCENT);
    pnSoft       = PNFromHex(PN_COLOR_SOFT);
    pnMuted      = PNFromHex(PN_COLOR_MUTED);
    %init;
}
