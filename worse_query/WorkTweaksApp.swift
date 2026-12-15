import SwiftUI

@main
struct WorkTweaksApp: App {
    init() {
        UserDefaults.standard.register(defaults: [
            "atomic_write": true,
            "wt.soundEffectsEnabled": true,
            // Language default: English (US) is the main language.
            "wt.language": "en-US"
        ])
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(WTLangStore.shared)
        }
    }
}
