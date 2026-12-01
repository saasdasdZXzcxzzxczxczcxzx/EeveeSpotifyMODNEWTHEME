import EeveeSpotifyC
import SwiftUI
import UIKit

enum Theme {
    static let spotifyGreen: Int = 0x1ED760
    static let launchAmoled = UserDefaults.amoled
    static let launchAccent = UserDefaults.accentRGB
    static let launchMidnight = UserDefaults.midnight

    // «Полночь»: black base like AMOLED, soft purple accent unless one is picked, tinted greys.
    static let midnightAccent: Int = 0xC9B6FF
    static var launchBlackBase: Bool { launchAmoled || launchMidnight }
    static var effectiveAccent: Int { launchAccent >= 0 ? launchAccent : (launchMidnight ? midnightAccent : -1) }

    static var accent: UIColor { color(accentOrGreen(effectiveAccent)) }

    static func accentOrGreen(_ rgb: Int) -> Int { rgb >= 0 ? rgb : spotifyGreen }

    static func color(_ rgb: Int) -> UIColor {
        UIColor(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
    }

    static func rgb(of color: UIColor) -> Int {
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        color.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Int(round(min(max(r, 0), 1) * 255)) << 16) | (Int(round(min(max(g, 0), 1) * 255)) << 8) | Int(round(min(max(b, 0), 1) * 255))
    }
}

func activateTheme() {
    guard Theme.launchBlackBase || Theme.effectiveAccent >= 0 else { return }
    let start = CFAbsoluteTimeGetCurrent()
    let swaps = EeveeInstallColorSwaps(Theme.launchBlackBase, Theme.effectiveAccent, Theme.launchMidnight)
    eeveeLog("[EeveeSpotify][Theme] AMOLED %d, midnight %d, accent %@, %d swaps (%.2f ms)", Theme.launchAmoled, Theme.launchMidnight,
          Theme.effectiveAccent >= 0 ? String(format: "#%06X", Theme.effectiveAccent) : "default", swaps,
          (CFAbsoluteTimeGetCurrent() - start) * 1000)
    DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
        var grey = 0, green = 0, uiColor = 0
        EeveeColorSwapStats(&grey, &green, &uiColor)
        eeveeLog("[EeveeSpotify][Theme] First 30 s: %d surfaces to black, %d layer greens and %d UIColor greens to accent", grey, green, uiColor)
    }
}

extension UserDefaults {
    static var amoled: Bool {
        get { container.bool(forKey: "eeveeAmoled") }
        set { container.set(newValue, forKey: "eeveeAmoled") }
    }

    static var midnight: Bool {
        get { container.bool(forKey: "eeveeMidnight") }
        set { container.set(newValue, forKey: "eeveeMidnight") }
    }

    static var accentRGB: Int {
        get { container.object(forKey: "eeveeAccent") as? Int ?? -1 }
        set { newValue < 0 ? container.removeObject(forKey: "eeveeAccent") : container.set(newValue, forKey: "eeveeAccent") }
    }
}
