import SwiftUI

// MARK: - iOS 18 icon pack: Before / After

/// One Before/After slot: label above, photo inside a
/// phone-bezel frame below.
struct IconPackPhoneSlot: View {
    @EnvironmentObject private var wtLang: WTLangStore

    /// Asset catalog image name ("IconPackBefore" /
    /// "IconPackAfter").
    let assetName: String
    /// Label key: "Before" / "After".
    let labelKey: String
    var showDynamicIslandPill: Bool = true

    /// The bezel color: always black, in both modes
    /// (fix round 8, item 5).
    private var bezelColor: Color { .black }

    var body: some View {
        VStack(alignment: .center, spacing: 8) {
            Text(wtLang.tr(labelKey))
                .font(.subheadline.weight(.semibold))
            ZStack {
                // The phone bezel: a rounded rectangle in
                // black, with a thin border so a black bezel
                // reads on dark screens.
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(bezelColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                    )
                // The photo, clipped to neat rounded
                // corners inside the bezel. Aspect ratio
                // 1170:2532 is the screenshots' own ratio
                // — the photo is never stretched.
                if let image = UIImage(named: assetName) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                        .padding(6)
                } else {
                    // Empty phone frame: no image is
                    // invented when the asset is absent.
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .fill(Color(.systemGroupedBackground))
                        .padding(6)
                        .aspectRatio(1170.0 / 2532.0, contentMode: .fit)
                }
                if showDynamicIslandPill {
                    DynamicIslandPill()
                }
            }
        }
    }
}

/// Two side-by-side Before/After slots. Drop this view
/// into any menu when the icon-pack feature lands.
struct IconPackBeforeAfterView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            IconPackPhoneSlot(assetName: "IconPackBefore", labelKey: "Before")
            IconPackPhoneSlot(assetName: "IconPackAfter", labelKey: "After")
        }
    }
}
