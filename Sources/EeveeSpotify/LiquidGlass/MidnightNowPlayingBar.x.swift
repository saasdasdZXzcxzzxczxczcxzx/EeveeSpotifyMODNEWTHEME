import EeveeSpotifyC
import Orion
import UIKit

struct MidnightNowPlayingBarGroup: HookGroup {}

// «Полночь»: the mini player as the prototype's floating card. A solid raised surface instead of
// the album color, 20 pt continuous corners and a rounded cover. Works on any iOS version and
// takes the place of the Liquid Glass bar while the theme is on.
enum MidnightNowPlayingBar {
    static let cardColor = UIColor(red: 0x24 / 255.0, green: 0x21 / 255.0, blue: 0x2C / 255.0, alpha: 1)
    static let cornerRadius: CGFloat = 20
    static let artworkRadius: CGFloat = 12

    private static var fillKey: UInt8 = 0
    private static weak var card: UIView?
    private static weak var artwork: UIView?
    private static var misses = 0

    static func style(_ container: UIViewController) {
        guard let host = container.viewIfLoaded else { return }
        host.backgroundColor = .clear

        if card?.isDescendant(of: host) != true {
            guard let found = findCard(in: host) else {
                if misses < 10 {
                    misses += 1
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak container] in
                        if let container { style(container) }
                    }
                }
                return
            }
            card = found
            artwork = nil
            misses = 0
            // Spotify keeps repainting the card with the album color; swallow those sets.
            let intercepted = EeveeInterceptBackground(found) { _ in }
            eeveeLog("[EeveeSpotify][Midnight] Now playing card %@ %@, color %@",
                     NSStringFromClass(type(of: found)), NSCoder.string(for: found.frame), intercepted ? "intercepted" : "FAILED")
        }
        guard let card else { return }

        // The fill is our own subview, so the interceptor on the card's layer does not touch it.
        let fill: UIView
        if let existing = objc_getAssociatedObject(card, &fillKey) as? UIView {
            fill = existing
        } else {
            fill = UIView()
            fill.isUserInteractionEnabled = false
            fill.backgroundColor = cardColor
            fill.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            objc_setAssociatedObject(card, &fillKey, fill, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        }
        if fill.superview !== card || card.subviews.first !== fill { card.insertSubview(fill, at: 0) }
        if fill.frame != card.bounds { fill.frame = card.bounds }

        if card.layer.cornerRadius != cornerRadius {
            card.layer.cornerRadius = cornerRadius
            card.layer.cornerCurve = .continuous
        }
        card.clipsToBounds = true

        if artwork?.isDescendant(of: card) != true { artwork = findArtwork(in: card) }
        if let artwork, artwork.layer.cornerRadius != artworkRadius {
            artwork.layer.cornerRadius = artworkRadius
            artwork.layer.cornerCurve = .continuous
            artwork.clipsToBounds = true
        }
    }

    // Same search as the glass bar: the widest opaque strip of mini-player height.
    private static func findCard(in root: UIView) -> UIView? {
        var best: UIView?
        var bestArea: CGFloat = 0
        var queue = [root]
        while !queue.isEmpty {
            let view = queue.removeFirst()
            queue += view.subviews
            guard !(view is UIVisualEffectView), let color = view.backgroundColor, color.isOpaqueish else { continue }
            let size = view.bounds.size
            guard size.width >= 200, size.height >= 40, size.height <= 160,
                  root.bounds.contains(view.convert(view.bounds, to: root)) else { continue }
            if size.width * size.height > bestArea {
                bestArea = size.width * size.height
                best = view
            }
        }
        return best
    }

    // The cover: the left-most square image that fills most of the card's height.
    private static func findArtwork(in card: UIView) -> UIView? {
        var best: UIView?
        var queue = card.subviews
        while !queue.isEmpty {
            let view = queue.removeFirst()
            queue += view.subviews
            guard view is UIImageView else { continue }
            let size = view.bounds.size
            guard size.height >= card.bounds.height * 0.5, abs(size.width - size.height) <= 2 else { continue }
            let x = view.convert(view.bounds, to: card).minX
            if best == nil || x < best!.convert(best!.bounds, to: card).minX { best = view }
        }
        return best
    }
}

class MidnightNowPlayingBarContainerHook: ClassHook<UIViewController> {
    typealias Group = MidnightNowPlayingBarGroup
    static let targetName = "_TtC18NowPlaying_BarImpl36NowPlayingBarContainerViewController"

    func viewDidLayoutSubviews() {
        orig.viewDidLayoutSubviews()
        MidnightNowPlayingBar.style(target)
    }
}

class MidnightNowPlayingBarHook: ClassHook<UIViewController> {
    typealias Group = MidnightNowPlayingBarGroup
    static let targetName = "_TtC18NowPlaying_BarImpl27NowPlayingBarViewController"

    func viewDidLayoutSubviews() {
        orig.viewDidLayoutSubviews()
        guard let container = target.parent,
              NSStringFromClass(type(of: container)).contains("NowPlayingBarContainer") else { return }
        MidnightNowPlayingBar.style(container)
    }
}

func activateMidnightNowPlayingBar() {
    guard Theme.launchMidnight else { return }
    let classes = [MidnightNowPlayingBarContainerHook.targetName, MidnightNowPlayingBarHook.targetName]
    guard classes.allSatisfy({ NSClassFromString($0) != nil }) else {
        eeveeLog("[EeveeSpotify][Midnight] Mini player skipped: bar class missing")
        return
    }
    MidnightNowPlayingBarGroup().activate()
    eeveeLog("[EeveeSpotify][Midnight] Mini player card on")
}
