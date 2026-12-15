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
        .offset(y: appeared ? 0 : -24)
        .opacity(appeared ? 1 : 0)
        .blur(radius: appeared ? 0 : 10)
        .onAppear {
            withAnimation(.introLiquid) { appeared = true }
        }
    }
}

// MARK: - Item 11: top-to-bottom liquid-blur entrance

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
    func introLiquidDrop(isActive: Bool, delay: Double = 0) -> some View {
        modifier(IntroLiquidDrop(isActive: isActive, delay: delay))
    }
}

extension Animation {
    static var introLiquid: Animation {
        .spring(response: 0.65, dampingFraction: 0.85, blendDuration: 0)
    }
}
