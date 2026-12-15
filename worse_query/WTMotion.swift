import SwiftUI

// MARK: - In-app motion

// MARK: - Hero drop-in (full intro treatment, replays)

struct WTHeroDropIn: ViewModifier {
    var delay: Double = 0

    @State private var active = false
    /// True once the entrance spring has settled — the
    /// blur filter can then leave the layer entirely.
    @State private var blurSettled = false
    @State private var appearGeneration = 0

    func body(content: Content) -> some View {
        Group {
            if blurSettled {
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
            .onDisappear { revealed = false }
    }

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
    @State private var appearGeneration = 0

    func body(content: Content) -> some View {
        Group {
            if blurSettled {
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
    func wtHeroDropIn(delay: Double = 0) -> some View {
        modifier(WTHeroDropIn(delay: delay))
    }

    func wtMenuTopDropIn(delay: Double = 0) -> some View {
        modifier(WTMenuTopDropIn(delay: delay))
    }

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
