import SwiftUI

// MARK: - Onboarding

struct IntroView: View {
    var onComplete: () -> Void

    private enum Phase {
        case pages
        case gating
    }

    @State private var phase: Phase = .pages
    @State private var appeared = false

    var body: some View {
        Group {
            if phase == .pages {
                WelcomeView {
                    withAnimation(.introLiquid) { phase = .gating }
                }
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity
                ))
            } else {
                IntroGatingView(onComplete: onComplete)
                .transition(.asymmetric(
                    insertion: .move(edge: .top).combined(with: .opacity),
                    removal: .opacity
                ))
            }
        }
        .animation(.introLiquid, value: phase)
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        // Item 11 — the intro itself arrives from the top:
        // it starts 24pt above, transparent and blurred
        // (liquid glass), then settles into place with one
        // smooth spring. `appeared` stays true afterwards,
        // so the phase change above is not re-animated.
        .offset(y: appeared ? 0 : -24)
        .opacity(appeared ? 1 : 0)
        .blur(radius: appeared ? 0 : 10)
        .onAppear {
            withAnimation(.introLiquid) { appeared = true }
        }
    }
}

// MARK: - Item 11: top-to-bottom liquid-blur entrance
//
// The intro's motion treatment, shared by the gating steps
// (and offered to WelcomeView's hero blocks at merge time):
// the text starts above its final place, transparent and
// blurred like liquid glass, then drops smoothly into
// place — one unhurried spring, no snap, no bounce. The
// blur is the liquid part: it is strongest while the text
// is still moving and clears exactly as the text lands.
// `delay` staggers rows so the page reads top to bottom.

struct IntroLiquidDrop: ViewModifier {
    var isActive: Bool
    var delay: Double = 0

    func body(content: Content) -> some View {
        content
            .offset(y: isActive ? 0 : -28)
            .opacity(isActive ? 1 : 0)
            .blur(radius: isActive ? 0 : 10)
            .animation(.introLiquid.delay(delay), value: isActive)
    }
}

extension View {
    /// Top-to-bottom entrance with smooth easing and a
    /// liquid-glass blur. Pass false while the content is
    /// off-stage (page not current / not yet appeared).
    func introLiquidDrop(isActive: Bool, delay: Double = 0) -> some View {
        modifier(IntroLiquidDrop(isActive: isActive, delay: delay))
    }
}

extension Animation {
    /// The intro's motion: one smooth, unhurried spring.
    /// Response 0.65s, barely underdamped — the text
    /// glides down and settles without overshoot.
    static var introLiquid: Animation {
        .spring(response: 0.65, dampingFraction: 0.85, blendDuration: 0)
    }
}
