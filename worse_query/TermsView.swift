import SwiftUI

// MARK: - Terms & Conditions (English only)
// Tweaks tab footer, next to License & Credits). Both use the

struct TermsView: View {
    var body: some View {
        WTGlassPage {
            TermsContent()
        }
        .navigationTitle("Terms & Conditions")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// drafted from the app's own LicenseView/README content —
struct TermsContent: View {
    @Environment(\.openURL) private var openURL

    private var clauses: [(title: String, body: String)] {
        [
            (
                "What WorkTweaks is",
                "WorkTweaks is a MobileGestalt tweak app for iOS 26 and 27, built by Adnan. It unlocks hidden device features — Dynamic Island tweaks, iPadOS Mode, custom region, and more — without a jailbreak, using the worse_query sandbox escape by ForceQuit OS."
            ),
            (
                "Your device, your responsibility",
                "Tweaks run on your own iPhone. You are responsible for your device, your Apple ID, and the data on it. WorkTweaks is installed with a free Apple ID certificate, which Apple limits to about 7 days — re-sign the app when it expires."
            ),
            (
                "Use at your own risk",
                "Tweaks modify system files (MobileGestalt, CacheExtra, and app data). A wrong value can stop a feature from working until you restore it. Every Apply saves a snapshot first, and you can restore it from the Backup tab."
            ),
            (
                "No warranty",
                "WorkTweaks is provided “as is”, without warranty of any kind. The developer is not liable for data loss, a broken setup, or an app that stops opening after an iOS update. Some features are honestly blocked on your iOS version — Battery & Jetsam diagnostics cannot read their folders on iOS 27.0.1, and worse_query is patched in iOS 27.3 beta 2 and later."
            ),
            (
                "Acceptable use",
                "Use WorkTweaks on your own device only. Do not use it to bypass paid features, to change other people's devices without permission, or to distribute tweaked apps that break the law. Respect the licenses of the projects credited in License & Credits."
            ),
            (
                "License",
                "WorkTweaks is free software under the GNU Affero General Public License v3.0. The core (worse_query) is GPL-3.0; the CacheExtra key knowledge from mond and the CacheData method from Nugget are AGPL-3.0. You may use, study, and share the app under those terms — see License & Credits for the full list."
            ),
            (
                "Changes to these terms",
                "These terms may change with new versions of WorkTweaks. The version shown in the app is the one that applies. If you keep using the app after a change, you accept the new terms."
            ),
        ]
    }

    var body: some View {
        Text("Please read these terms before using WorkTweaks. By using the app, you agree to them.")
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)

        WTSectionCard(header: "Terms & Conditions") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(clauses.enumerated()), id: \.offset) { index, clause in
                    if index > 0 {
                        Divider()
                            .padding(.leading, 14)
                    }
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(index + 1).")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(Color.accentColor)
                            .frame(minWidth: 22, alignment: .leading)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(clause.title)
                                .font(.subheadline.weight(.semibold))
                            Text(clause.body)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }
            }
            .padding(.vertical, 4)
        }
    }
}
