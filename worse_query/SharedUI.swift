import SwiftUI

// MARK: - Shared UI pieces

// MARK: - Large Text layout

extension DynamicTypeSize {
    /// True from .xxLarge up, including .xxxLarge and all
    /// Accessibility sizes.
    var wtIsLargeText: Bool { self >= .xxLarge }
}

// MARK: - Shared menu motion (v8.0)

extension Animation {
    /// The app's menu animation: ease-in-out, 0.25s.
    static var wtMenu: Animation { .easeInOut(duration: 0.25) }
}

// MARK: - Liquid Glass card surface

struct WTGlassCard: ViewModifier {
    var cornerRadius: CGFloat = 16

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(
                .regular,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        } else {
            // iOS 17–25: no Liquid Glass API — same shape, regular
            // material background instead so cards stay readable.
            content.background(
                .regularMaterial,
                in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
        }
    }
}

extension View {
    func wtGlassCard(cornerRadius: CGFloat = 16) -> some View {
        modifier(WTGlassCard(cornerRadius: cornerRadius))
    }
}

// MARK: - Glass page scaffolding

// MARK: - Landscape tab-bar clearance

enum WTTabBarClearance {
    static func height(verticalSizeClass: UserInterfaceSizeClass?, dynamicTypeSize: DynamicTypeSize, portrait portraitHeight: CGFloat) -> CGFloat {
        guard verticalSizeClass == .compact else { return portraitHeight }
        return dynamicTypeSize.wtIsLargeText ? 112 : 96
    }
}

struct WTGlassPage<Content: View>: View {
    @EnvironmentObject private var lang: WTLangStore
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    var scrollScaleEffect: Bool = false

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @ViewBuilder let content: () -> Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                content()

                Color.clear.frame(height: WTTabBarClearance.height(verticalSizeClass: verticalSizeClass, dynamicTypeSize: dynamicTypeSize, portrait: dynamicTypeSize.wtIsLargeText ? 56 : 24))
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .wtScrollScaleEffect(enabled: scrollScaleEffect)
        }
        .background(Color(.systemGroupedBackground))
        // Named scroll space for the scale effect above;
        // inert when the effect is off.
        .coordinateSpace(name: "wtGlassPageScroll")
    }
}

struct WTSectionCard<Content: View>: View {
    var header: String? = nil
    var headerIcon: String? = nil
    var footer: String? = nil
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let header {
                HStack(spacing: 5) {
                    if let headerIcon {
                        Image(systemName: headerIcon)
                            .foregroundStyle(Color.accentColor)
                    }
                    Text(header)
                }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
            }

            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .buttonStyle(.plain)
            .wtGlassCard(cornerRadius: 16)

            if let footer {
                Text(footer)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .wtScrollReveal()
    }
}

// MARK: - Per-tab page header (v8.0 fix)

struct WTPageHeader: View {
    var kicker: String
    var title: String
    var subtitle: String
    var friend: MascotFriendKind? = nil

    /// Mascot master switch (fix round 10, Task F): the header
    /// friend hides with the rest of the mascots when off.
    @AppStorage("wt.mascotsEnabled") private var mascotsEnabled = false

    private var leadingFriend: MascotFriendKind? {
        guard let friend else { return nil }
        let all = MascotFriendKind.allCases
        let idx = all.firstIndex(of: friend) ?? 0
        return all[(idx + 1) % all.count]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            if let leadingFriend, mascotsEnabled {
                MascotFriendView(kind: leadingFriend, size: 30)
                    .padding(.top, 4)
                    .allowsHitTesting(false)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(kicker)
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Color.accentColor)
                Text(title)
                    .font(.system(size: 34, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            if let friend, mascotsEnabled {
                MascotFriendView(kind: friend, size: 30)
                    .padding(.top, 4)
                    .allowsHitTesting(false)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .wtMenuTopDropIn()
    }
}

// MARK: - Manual restart guide

enum ManualRestartGuide {
    static let title = "Restart Manually"
    static let message = "Restart manually: press Volume Up, then Volume Down, then hold the Side button until the Apple logo appears — or go to Settings > General > Shut Down, slide to power off, then turn the device back on."
}

struct RowIcon: View {
    let systemImage: String
    var color: Color = .accentColor

    var body: some View {
        Image(systemName: systemImage)
            .font(.body)
            .foregroundStyle(color)
            .frame(minWidth: 30)
    }
}

// MARK: - Supported releases table
// Used in License & Credits and on the unsupported screen.

struct SupportedReleaseRow: View {
    @EnvironmentObject private var wtLang: WTLangStore
    let release: SupportedRelease

    private var isPartialRestoreOnly273: Bool {
        ["24C5049d", "24C5049f", "24C5058a", "24C65"].contains(release.build)
    }

    private var partialSupportLabelKey: String {
        isPartialRestoreOnly273
            ? "Partially Supported — Only Partial Restore"
            : "Partially Supported — Only App Data & Airlift"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(release.version)
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Text(release.build)
                    .font(.system(.subheadline, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Text("\(release.notes) • \(release.releaseDate)")
                .font(.caption)
                .foregroundStyle(.secondary)
            if release.partial {
                Text(wtLang.tr(partialSupportLabelKey))
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 2)
    }
}
