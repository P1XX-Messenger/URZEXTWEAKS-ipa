import SwiftUI

enum AppTab: Hashable {
    case sandbox, tweaks, extra, backup, log
}

struct RootView: View {
    @StateObject private var console = Console()
    @StateObject private var gestalt = GestaltManager.shared
    @StateObject private var respringCenter = RespringCenter.shared
    @StateObject private var langStore = WTLangStore.shared
    @AppStorage("wt.welcomeV2Seen") private var welcomeSeen = false
    @State private var selectedTab: AppTab = .sandbox
    @State private var tabSoundArmed = false

    var body: some View {
        Group {
            if !welcomeSeen {
                IntroView { welcomeSeen = true }
            } else if SupportInfo.isSupported {
                tabView
            } else {
                // 3. Unsupported build → no tab UI, ever.
                UnsupportedView()
            }
        }
        .tint(langStore.theme.accent)
        .environmentObject(langStore)
        // mond: root overlay presenting the respring web view.
        .overlay {
            if respringCenter.show {
                ZStack {
                    RespringView()
                        .brightness(-1.0)
                        .ignoresSafeArea()

                    if respringCenter.canDismiss {
                        VStack {
                            Spacer()
                            Text(langStore.tr("Respring did not trigger on this device."))
                                .font(.footnote)
                                .foregroundStyle(.white)
                            Button(langStore.tr("Close — reboot manually instead")) {
                                respringCenter.dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            .padding(.bottom, 40)
                        }
                    }
                }
            }
        }
    }

    private var tabView: some View {
        TabView(selection: $selectedTab) {
            SandboxView(console: console)
                .tabItem { Label(langStore.tr("Menu"), systemImage: "square.grid.2x2") }
                .tag(AppTab.sandbox)

            TweaksView(console: console, manager: gestalt,
                       onOpenSandbox: { selectedTab = .sandbox },
                       onOpenExtra: { selectedTab = .extra },
                       onOpenBackup: { selectedTab = .backup })
                .tabItem { Label("Tweaks", systemImage: "slider.horizontal.3") }
                .tag(AppTab.tweaks)

            CacheExtraView(manager: gestalt)
                .tabItem { Label(langStore.tr("Extra"), systemImage: "key") }
                .tag(AppTab.extra)

            BackupView(manager: gestalt)
                .tabItem { Label(langStore.tr("Backup"), systemImage: "externaldrive.badge.timemachine") }
                .tag(AppTab.backup)

            LogView(console: console)
                .tabItem { Label("Log", systemImage: "terminal") }
                .tag(AppTab.log)
        }
        .onChange(of: selectedTab) { _, _ in
            guard tabSoundArmed else { return }
            SoundEffects.playSwipe()
        }
        .animation(.introLiquid, value: selectedTab)
        .onAppear {
            console.start()
            WTRustLog.install()
            gestalt.load()
            UpdateChecker.shared.checkIfNeeded()
            DispatchQueue.main.async { tabSoundArmed = true }
        }
    }
}
