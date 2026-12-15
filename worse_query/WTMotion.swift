import SwiftUI

// MARK: - In-app motion

// MARK: - Hero drop-in (full intro treatment, replays)

struct WTHeroDropIn: ViewModifier {
    var delay: Double = 0

    @State private var active = false
    /// True once the entrance spring has settled — the
    /// blur filter can then leave the layer entirely.
    @State private var blurSettled = false
    /// Guards the settle timer against a quick disappear
    /// + re-appear: a stale timer must not strip the blur
    /// mid-entrance. (@State storage is shared across
    /// struct copies, so reading it in the delayed
    /// closure sees the current generation, not the
    /// capture-time one.)
    @State private var appearGeneration = 0

    func body(content: Content) -> some View {
        Group {
            if blurSettled {
                // Entrance finished: same offset/opacity, no
                // blur filter at all — the hero scrolls as a
                // plain layer from here on.
                content
                    .offset(y: active ? 0 : -28)
                    .opacity(active ? 1 : 0)
                    .animation(.introLiquid.delay(delay), value: active)
            } else {
                content
                    .offset(y: active ? 0 : -28)
                    .opacity(active ? 1 : 0)
                    .blur(radius: active ? 0 : 10)
                    .animation(.introLiquid.delay(delay), value: active)
            }
        }
        .onAppear {
            appearGeneration += 1
            let generation = appearGeneration
            blurSettled = false
            active = true
            // The spring's response is 0.65s; +0.5s margin
            // covers its settle tail (damping 0.85 overshoots
            // slightly). At that point the radius is ~0, so
            // dropping the filter is invisible.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65 + delay + 0.5) {
                if generation == appearGeneration && active {
                    blurSettled = true
                }
            }
        }
        .onDisappear {
            active = false
            blurSettled = false
        }
    }
}

// MARK: - Scroll reveal (card treatment, live visibility)

struct WTScrollReveal: ViewModifier {
    var delay: Double = 0.08

    @State private var revealed = false

    func body(content: Content) -> some View {
        content
            .offset(y: revealed ? 0 : -24)
            .opacity(revealed ? 1 : 0)
            .animation(.introLiquid.delay(delay), value: revealed)
            .background(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { check(proxy.frame(in: .global)) }
                        .onChange(of: proxy.frame(in: .global)) { _, frame in
                            check(frame)
                        }
                }
            )
            // Replay on menu entry/switch: leaving the page
            // hides the cards again, so returning drops them
            // in like the first time. (Scrolling off-screen
            // does NOT fire this — a non-lazy VStack keeps
            // its cards mounted — so the scroll-out hide
            // below is what replays the drop while staying
            // in a menu.)
            .onDisappear { revealed = false }
    }

    /// Reveals when any part of the card is inside the
    /// viewport (top edge below the screen bottom, bottom
    /// edge below the screen top); hides only once it is
    /// fully out AND 32pt past the edge. The 32pt
    /// hysteresis band stops a card sitting exactly on the
    /// viewport edge from flickering between revealed and
    /// hidden on scroll jitter. The offset/opacity
    /// modifiers never move the layout frame, so reading
    /// the frame cannot feed back into itself, and the
    /// state only flips at a boundary — scrolling itself
    /// costs a few float compares per card per frame.
    private func check(_ frame: CGRect) {
        let viewportHeight = UIScreen.main.bounds.height
        let hideMargin: CGFloat = 32
        let inView = frame.maxY > 0 && frame.minY < viewportHeight
        let wellOutOfView = frame.maxY < -hideMargin || frame.minY > viewportHeight + hideMargin
        if inView {
            if !revealed { revealed = true }
        } else if wellOutOfView {
            if revealed { revealed = false }
        }
    }
}

// MARK: - Menu-switch top drop-in

struct WTMenuTopDropIn: ViewModifier {
    var delay: Double = 0

    @State private var active = false
    /// True once the entrance spring has settled — the
    /// blur filter can then leave the layer entirely.
    @State private var blurSettled = false
    /// Guards the settle timer against a quick disappear
    /// + re-appear: a stale timer must not strip the blur
    /// mid-entrance.
    @State private var appearGeneration = 0

    func body(content: Content) -> some View {
        Group {
            if blurSettled {
                // Entrance finished: same offset/opacity/
                // scale, no blur filter at all — the header
                // scrolls as a plain layer from here on.
                content
                    .offset(y: active ? 0 : -28)
                    .opacity(active ? 1 : 0)
                    .scaleEffect(active ? 1.0 : 0.96, anchor: .top)
                    .animation(.introLiquid.delay(delay), value: active)
            } else {
                content
                    .offset(y: active ? 0 : -28)
                    .opacity(active ? 1 : 0)
                    .scaleEffect(active ? 1.0 : 0.96, anchor: .top)
                    .blur(radius: active ? 0 : 10)
                    .animation(.introLiquid.delay(delay), value: active)
            }
        }
        .onAppear {
            appearGeneration += 1
            let generation = appearGeneration
            blurSettled = false
            active = true
            // The spring's response is 0.65s; +0.5s margin
            // covers its settle tail (damping 0.85 overshoots
            // slightly). At that point the radius is ~0, so
            // dropping the filter is invisible.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.65 + delay + 0.5) {
                if generation == appearGeneration && active {
                    blurSettled = true
                }
            }
        }
        .onDisappear {
            active = false
            blurSettled = false
        }
    }
}

extension View {
    /// Full intro hero entrance (offset −28, opacity, blur
    /// 10 → 0, `.introLiquid` spring), replayed on every
    /// appearance. For page headers and other single hero
    /// elements — not for lists of cards.
    func wtHeroDropIn(delay: Double = 0) -> some View {
        modifier(WTHeroDropIn(delay: delay))
    }

    func wtMenuTopDropIn(delay: Double = 0) -> some View {
        modifier(WTMenuTopDropIn(delay: delay))
    }

    /// Scroll reveal for a section card or block: drops in
    /// (offset −24, opacity, `.introLiquid` spring) whenever
    /// it enters the viewport, scrolling down or back up,
    /// and hides again when it scrolls fully out — so the
    /// drop replays on scroll-back, on menu entry and on
    /// tab switch, not just once on fresh install.
    /// Default delay 0.08s — the intro's first stagger step
    /// behind the page hero. No blur — see WTMotion's
    /// header for why cards skip it.
    func wtScrollReveal(delay: Double = 0.08) -> some View {
        modifier(WTScrollReveal(delay: delay))
    }

    func wtScrollScaleEffect(enabled: Bool = false) -> some View {
        modifier(WTScrollScaleEffect(enabled: enabled))
    }
}

// MARK: - Sandbox scroll scale

struct WTScrollScaleEffect: ViewModifier {
    var enabled: Bool = false

    func body(content: Content) -> some View {
        if enabled {
            content.visualEffect { content, proxy in
                let offset = proxy.frame(in: .named("wtGlassPageScroll")).minY
                let progress = min(max(-offset / 300, 0), 1)
                let eased = progress * progress * (3 - 2 * progress)
                let scale = 1.0 - 0.03 * eased
                return content.scaleEffect(scale, anchor: .top)
            }
        } else {
            content
        }
    }
}
