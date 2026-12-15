import SwiftUI

// MARK: - Tweaky's friends

enum MascotFriendKind: CaseIterable {
    case tweaky, star, cloud, cat, rocket
}

enum MascotSettings {
    static let enabledKey = "wt.mascotsEnabled"
    static var enabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? false
    }
}

/// One mascot slot, rendered at the given size.
struct MascotFriendView: View {
    var kind: MascotFriendKind
    var size: CGFloat = 24

    var body: some View {
        switch kind {
        case .tweaky:
            TweakyMascot(size: size)
        case .star:
            IPhoneSymbol(systemName: "iphone", size: size)
        case .cloud:
            IPhoneSymbol(systemName: "iphone.gen1", size: size)
        case .cat:
            IPhoneSymbol(systemName: "iphone", size: size)
        case .rocket:
            IPhoneSymbol(systemName: "iphone.gen1", size: size)
        }
    }
}

/// A real iPhone SF Symbol, sized to the mascot slot.
private struct IPhoneSymbol: View {
    var systemName: String
    var size: CGFloat = 24

    var body: some View {
        Image(systemName: systemName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(.primary)
            .accessibilityHidden(true)
    }
}

// MARK: - Card mascot row

struct WTCardMascotRow: View {
    var variant: Int = 0
    var size: CGFloat = 20

    @AppStorage("wt.mascotsEnabled") private var mascotsEnabled = false

    /// The eight friends for a variant, in row order
    /// (left to right) — a rotating window of eight over
    /// the five mascot slots, so every card shows a
    /// different lineup. Also used by the intro
    /// (WelcomeView), which rotates the lineup with the
    /// page and shows the first six.
    static func kinds(for variant: Int) -> [MascotFriendKind] {
        let all = MascotFriendKind.allCases
        let start = ((variant % all.count) + all.count) % all.count
        return (0..<8).map { all[(start + $0) % all.count] }
    }

    var body: some View {
        if mascotsEnabled {
            // The lineup repeats an artwork (only the
            // Apple logo and two iPhone symbols exist),
            // so the row is keyed by position, not by
            // kind — keying by kind would collide.
            HStack(spacing: 16) {
                ForEach(Array(Self.kinds(for: variant).enumerated()), id: \.offset) { _, kind in
                    MascotFriendView(kind: kind, size: size)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .allowsHitTesting(false)
        }
    }
}
