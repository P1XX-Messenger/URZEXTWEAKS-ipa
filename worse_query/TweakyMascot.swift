import SwiftUI

// MARK: - Tweaky, the WorkTweaks mascot

struct TweakyMascot: View {
    /// Logo size in points. The onboarding corners use 30;
    /// the Tweaks tab uses 64.
    var size: CGFloat = 30

    var body: some View {
        Image(systemName: "apple.logo")
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(.primary)
            .accessibilityHidden(true)
    }
}
