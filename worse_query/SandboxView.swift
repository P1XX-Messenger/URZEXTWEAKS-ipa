import SwiftUI

// MARK: - Sandbox tab (v3.0: utilities as their own menus)

struct SandboxView: View {
    @ObservedObject var console: Console
    @EnvironmentObject private var lang: WTLangStore
    @Environment(\.openURL) private var openURL
    @ObservedObject private var updateChecker = UpdateChecker.shared
    @State private var path = "/private/var/mobile/Containers/Shared/AppGroup/"
    @State private var sandboxHandle: Int64?
    @State private var groupText = AppGroupResolver.configuredGroup
    /// Language picker sheet (v7.0 flag-themed UI).
    @State private var showLanguagePicker = false

    @AppStorage("wt.tweaksFeatureEnabled") private var tweaksEnabled = false
    @AppStorage("wt.tweaksUIVersion") private var tweaksUIVersion = "new"
    /// UI sounds on/off (v5.1): soft tap on menus and
    /// features, soft swipe on tab switches. On by default.
    @AppStorage("wt.soundEffectsEnabled") private var soundEffectsEnabled = true
    /// Mascots on/off (fix round 10, Task F): when off, Tweaky
    /// and friends disappear from the UI. On by default.
    @AppStorage("wt.mascotsEnabled") private var mascotsEnabled = false

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    /// Translated support line under the app name, e.g.
    /// "Supported iOS • iOS 27.0.1 (24A446)".
    private var supportLine: String {
        if SupportInfo.isPartiallySupported {
            return lang.tr("Partially Supported iOS • %@", SupportInfo.deviceSummary)
        }
        if SupportInfo.isSupported {
            return lang.tr("Supported iOS • %@", SupportInfo.deviceSummary)
        }
        return lang.tr("Unsupported iOS • %@", SupportInfo.deviceSummary)
    }

    /// Translated support value for the device-details rows.
    private var supportValue: String {
        if SupportInfo.isPartiallySupported { return lang.tr("Partially Supported") }
        if SupportInfo.isSupported { return lang.tr("Supported") }
        return lang.tr("Unsupported")
    }

    private var sandboxHeader: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("WORKTWEAKS • SANDBOX")
                    .font(.system(size: 13, weight: .semibold))
                    .tracking(1.5)
                    .foregroundStyle(Color.accentColor)
                HStack(spacing: 8) {
                    Text("Sandbox")
                        .font(.system(size: 34, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    // Fork: premium gating removed — no subscription pill.
                    EmptyView()
                    Spacer(minLength: 0)
                }
                Text(supportLine)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    var body: some View {
        NavigationStack {
            WTGlassPage(scrollScaleEffect: true) {
                sandboxHeader.wtMenuTopDropIn()

                WTSectionCard {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 14) {
                            Image(uiImage: WTHeaderIcon.image(for: lang.language))
                                .resizable()
                                .scaledToFit()
                                .frame(width: 64, height: 64)
                                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                            VStack(alignment: .leading, spacing: 3) {
                                (Text("WorkTweaks")
                                    .font(.title3.weight(.semibold))
                                + Text(" v\(appVersion)")
                                    .font(.caption)
                                    .foregroundStyle(lang.theme.accent))
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                Text(lang.language.versionLabel)
                                    .fixedSize(horizontal: false, vertical: true)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                HStack(alignment: .center, spacing: 5) {
                                    Image(systemName: SupportInfo.isSupported ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                                        .foregroundStyle(SupportInfo.isSupported ? Color.accentColor : .orange)
                                    Text(supportLine)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                if updateChecker.updateAvailable, let latest = updateChecker.latestVersion {
                                    Button {
                                        SoundEffects.playTap()
                                        if let url = updateChecker.latestReleaseURL {
                                            openURL(url)
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            Image(systemName: "arrow.down.circle.fill")
                                            Text(lang.tr("Update available: v%@ — tap to view the release.", latest))
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.green)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 14)

                        Divider()
                            .padding(.leading, 14)

                        VStack(alignment: .leading, spacing: 6) {
                            deviceInfoRow(lang.tr("Model"), machineName())
                            deviceInfoRow(lang.tr("iOS Version"), SupportInfo.deviceVersion)
                            deviceInfoRow(lang.tr("Build"), SupportInfo.deviceBuild)
                            deviceInfoRow(lang.tr("Support"), supportValue)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)

                        Divider()
                            .padding(.leading, 14)

                        Button {
                            showLanguagePicker = true
                        } label: {
                            HStack(spacing: 10) {
                                Text(lang.tr("Language"))
                                    .font(.subheadline)
                                Spacer(minLength: 0)
                                Text(lang.language.displayName)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.tertiary)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })

                        Divider()
                            .padding(.leading, 14)

                        WTCardMascotRow(variant: 2)
                    }
                }
                .sheet(isPresented: $showLanguagePicker) {
                    LanguagePickerSheet()
                }

                WTSectionCard(header: lang.tr("Tweaks"), headerIcon: SupportInfo.tweaksMenuUnlocked ? "slider.horizontal.3" : "lock.fill") {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(lang.tr("Start Tweaks Feature"), isOn: $tweaksEnabled)
                            .font(.subheadline.weight(.semibold))
                            .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
                            .disabled(!SupportInfo.tweaksMenuUnlocked)
                        if SupportInfo.tweaksMenuUnlocked {
                            Text(lang.tr("Unlocks the Tweaks tab. Turn this on to start using tweaks."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text(lang.tr("Tweaks are locked on this iOS version — they need iOS 27.0 developer beta 1 through iOS 27.3 beta 1."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Divider()
                            .padding(.vertical, 4)

                        VStack(alignment: .leading, spacing: 6) {
                            Text(lang.tr("Tweaks UI"))
                                .font(.subheadline.weight(.semibold))
                            Picker(lang.tr("Tweaks UI"), selection: $tweaksUIVersion) {
                                Text(lang.tr("New UI")).tag("new")
                                Text(lang.tr("Aesthetic UI")).tag("aesthetic")
                                Text(lang.tr("Simple UI")).tag("simple")
                            }
                            .pickerStyle(.segmented)
                            Text(lang.tr("Applies to the Tweaks tab only."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Divider()
                            .padding(.vertical, 4)

                        // UI sounds — soft tap on menus and
                        // features, soft swipe on tab switches.
                        VStack(alignment: .leading, spacing: 6) {
                            Toggle(lang.tr("Sound Effects"), isOn: $soundEffectsEnabled)
                                .font(.subheadline.weight(.semibold))
                                .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
                            Text(lang.tr("Plays a soft sound when you tap menus and features. Respects the silent switch."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Divider()
                            .padding(.vertical, 4)

                        VStack(alignment: .leading, spacing: 6) {
                            Toggle(lang.tr("Mascots"), isOn: $mascotsEnabled)
                                .font(.subheadline.weight(.semibold))
                                .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
                            Text(lang.tr("Show Tweaky and friends on cards and in the intro."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    // Master switch and sounds toggle
                    // animate instead of snapping (v8.0).
                    .animation(.wtMenu, value: tweaksEnabled)
                    .animation(.wtMenu, value: tweaksUIVersion)
                    .animation(.wtMenu, value: soundEffectsEnabled)
                    .animation(.wtMenu, value: mascotsEnabled)
                }

                WTSectionCard(header: lang.tr("System"), headerIcon: "gearshape") {
                    VStack(alignment: .leading, spacing: 0) {
                        utilityRow("Sandbox Escape", systemImage: "lock.open") {
                            SandboxEscapePage(path: $path, sandboxHandle: $sandboxHandle)
                        }
                        Divider().padding(.leading, 14)
                        utilityRow(lang.tr("Path Enumeration"), systemImage: "list.bullet.indent") {
                            PathEnumerationPage(path: path)
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("App Group", systemImage: "person.2") {
                            AppGroupPage(groupText: $groupText)
                        }
                    }
                }

                WTSectionCard(header: lang.tr("Media"), headerIcon: "photo") {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 10) {
                            RowIcon(systemImage: "externaldrive.fill")
                            Text(lang.tr("Disable Full Liquid Glass"))
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(lang.tr("(PC only)"))
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer(minLength: 0)
                            Image(systemName: "lock.fill")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        Divider().padding(.leading, 14)
                        utilityRow("PosterBoard", systemImage: "photo") {
                            PosterBoardView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow(lang.tr("Cache Data Cleaner"), systemImage: "trash") {
                            CacheCleanerView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Splash Ad Cache Lock", systemImage: "shield.slash") {
                            AdCacheBlockerView()
                        }
                    }
                }

                WTSectionCard(header: lang.tr("v8.0 Feature"), headerIcon: "arrow.triangle.2.circlepath") {
                    VStack(alignment: .leading, spacing: 0) {
                        highRiskUtilityRow(lang.tr("Disable Thermal"), systemImage: "thermometer") {
                            DisableThermalView()
                        }
                        Divider().padding(.leading, 14)
                        highRiskUtilityRow(lang.tr("Enable Thermal"), systemImage: "arrow.uturn.backward") {
                            EnableThermalView()
                        }
                        Divider().padding(.leading, 14)
                        highRiskUtilityRow(lang.tr("Disable Dynamic Island"), systemImage: "iphone") {
                            DisableDynamicIslandView()
                        }
                        Divider().padding(.leading, 14)
                        highRiskUtilityRow(lang.tr("Disable OTA"), systemImage: "arrow.down.circle") {
                            DisableOTAView()
                        }
                        Divider().padding(.leading, 14)
                        highRiskUtilityRow(lang.tr("iOS 18 Icon Pack"), systemImage: "square.grid.2x2") {
                                IconPackView()
                            }
                    }
                }

                WTSectionCard(header: lang.tr("Diagnostics"), headerIcon: "stethoscope") {
                    VStack(alignment: .leading, spacing: 0) {
                        utilityRow("Battery & Thermal", systemImage: "battery.100") {
                            BatteryDiagnosticsView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Jetsam & Crash", systemImage: "doc.text.magnifyingglass") {
                            CrashDiagnosticsView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow(lang.tr("Configuration Profiles"), systemImage: "person.badge.key") {
                            ProfileViewerView()
                        }
                    }
                }

                WTSectionCard(header: lang.tr("Files & Sharing"), headerIcon: "folder") {
                    VStack(alignment: .leading, spacing: 0) {
                        utilityRow(lang.tr("App Data"), systemImage: "folder") {
                            AppDataView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Adnan.120hz Repository", systemImage: "shippingbox") {
                            RepositoryView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Save Vault", systemImage: "archivebox") {
                            SaveVaultView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Wi-Fi File Sharing", systemImage: "wifi") {
                            WiFiShareView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Voice Memos & AI Cache", systemImage: "waveform") {
                            VoiceMemosAIView()
                        }
                    }
                }

                WTSectionCard(header: lang.tr("Pairing & Airlift"), headerIcon: "airplane") {
                    VStack(alignment: .leading, spacing: 0) {
                        utilityRow(lang.tr("Get Pairing File"), systemImage: "key.fill") {
                            PairingView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow("Airlift", systemImage: "airplane") {
                            AirliftView()
                        }
                        Divider().padding(.leading, 14)
                        utilityRow(lang.tr("All data changed"), systemImage: "clock.arrow.circlepath") {
                            AllDataChangedView()
                        }
                    }
                }

                WTSectionCard(header: "Log", headerIcon: "terminal") {
                    VStack(alignment: .leading, spacing: 0) {
                        ScrollViewReader { proxy in
                            ScrollView {
                                Text(console.output)
                                    .font(.system(.footnote, design: .monospaced))
                                    .textSelection(.enabled)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id("bottom")
                            }
                            .frame(height: 240)
                            .onChange(of: console.output) { _, _ in
                                withAnimation(.wtMenu) {
                                    proxy.scrollTo("bottom", anchor: .bottom)
                                }
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 10)
                        .padding(.bottom, 6)

                        Divider()
                            .padding(.leading, 14)

                        Button {
                            console.output = ""
                        } label: {
                            Text(lang.tr("Clear"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .navigationTitle("Sandbox")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func utilityRow<Destination: View>(_ title: String, systemImage: String, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 10) {
                RowIcon(systemImage: systemImage)
                Text(title)
                    .font(.subheadline)
                    // Wrap the label instead of truncating it at
                    // Large Text.
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
    }

    private func highRiskUtilityRow<Destination: View>(_ title: String, systemImage: String, @ViewBuilder destination: () -> Destination) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 10) {
                RowIcon(systemImage: systemImage)
                Text(title)
                    .font(.subheadline)
                    // Wrap the label instead of truncating it at
                    // Large Text.
                    .fixedSize(horizontal: false, vertical: true)
                Text(lang.tr("HIGH RISK"))
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.red, in: Capsule())
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
    }

    /// One label/value line of the identity card's device-details
    /// block.
    private func deviceInfoRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                // Long values (build strings) wrap instead of
                // truncating at Large Text.
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.trailing)
        }
        .font(.caption)
    }
}

// MARK: - Sandbox Escape page

struct SandboxEscapePage: View {
    @EnvironmentObject private var lang: WTLangStore
    @Binding var path: String
    @Binding var sandboxHandle: Int64?

    private var isConsumed: Bool {
        (sandboxHandle ?? -255) > 0
    }

    var body: some View {
        WTGlassPage {
            WTSectionCard(header: lang.tr("Target Path")) {
                TextField(lang.tr("Target"), text: $path)
                    .disabled(isConsumed)
                    .disableAutocorrection(true)
                    .textInputAutocapitalization(.never)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 11)
            }
            .wtMenuTopDropIn()

            WTSectionCard(header: lang.tr("Escape")) {
                VStack(alignment: .leading, spacing: 0) {
                    Button {
                        sandboxHandle = consumeExtension(path)
                    } label: {
                        Text(lang.tr("Consume Sandbox Extension"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                    .disabled(path.isEmpty || isConsumed)

                    Divider()
                        .padding(.leading, 14)

                    Button {
                        if let handle = sandboxHandle {
                            releaseExtension(handle)
                        }
                        sandboxHandle = nil
                    } label: {
                        Text(lang.tr("Release Sandbox Extension"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                    .disabled(!isConsumed)
                }
                // Consume/release state changes animate
                // instead of snapping (v8.0 menu motion).
                .animation(.wtMenu, value: isConsumed)
            }

            WTSectionCard(header: lang.tr("Utilities")) {
                ShareLink(item: URL(fileURLWithPath: path)) {
                    Label(lang.tr("Share Contents"), systemImage: "square.and.arrow.up")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                }
                .disabled(path.isEmpty)
            }
        }
        .navigationTitle("Sandbox Escape")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Path Enumeration page

struct PathEnumerationPage: View {
    @EnvironmentObject private var lang: WTLangStore
    let path: String

    var body: some View {
        WTGlassPage {
            WTSectionCard(header: lang.tr("Enumeration")) {
                VStack(alignment: .leading, spacing: 0) {
                    // Reliable, but insanely slow
                    Button {
                        leakPaths(path)
                    } label: {
                        Text("Get Paths (pathleak)")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }

                    Divider()
                        .padding(.leading, 14)

                    // Only works on directories that can get a parent
                    // directory extension (AppGroup and System on 27.x)
                    Button {
                        listPaths(path)
                    } label: {
                        Text("Get Paths (parentdir)")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                }
                .disabled(path.isEmpty)
            }
            .wtMenuTopDropIn()
        }
        .navigationTitle(lang.tr("Path Enumeration"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - App Group page

struct AppGroupPage: View {
    @EnvironmentObject private var lang: WTLangStore
    @Binding var groupText: String

    var body: some View {
        WTGlassPage {
            WTSectionCard(header: "App Group", footer: lang.tr("Error -1 means the signed app cannot access its App Group container. Diagnostics reads the groups from your signed provisioning profile and probes them all. If it reports no signed groups, the IPA was signed without an App Group and must be re-signed with one — no name typed here can fix that.")) {
                VStack(alignment: .leading, spacing: 0) {
                    TextField("App Group ID", text: $groupText)
                        .disableAutocorrection(true)
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)

                    Divider()
                        .padding(.leading, 14)

                    Button {
                        AppGroupResolver.configuredGroup = groupText
                        print("[AppGroup] configured group set to: \(groupText)")
                        AppGroupResolver.logDiagnostics()
                    } label: {
                        Text(lang.tr("Save App Group ID"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }

                    Divider()
                        .padding(.leading, 14)

                    Button {
                        AppGroupResolver.logDiagnostics()
                    } label: {
                        Text(lang.tr("App Group Diagnostics"))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                }
            }
            .wtMenuTopDropIn()
        }
        .navigationTitle("App Group")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Language picker sheet (v7.0)

struct LanguagePickerSheet: View {
    @EnvironmentObject private var lang: WTLangStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(WTLanguage.allCases) { language in
                        Button {
                            lang.setLanguage(language.rawValue)
                            SoundEffects.playTap()
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                if language == .system {
                                    Image(systemName: "globe")
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(lang.tr("System"))
                                            .foregroundStyle(.primary)
                                        Text(WTSystemLanguage.resolve().displayName)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                } else {
                                    Text(language.displayName)
                                        .foregroundStyle(.primary)
                                }
                                Spacer()
                                if lang.selection == language {
                                    Image(systemName: "checkmark")
                                        .foregroundStyle(lang.theme.accent)
                                }
                            }
                        }
                    }
                } footer: {
                    Text(lang.tr("Follow the language set in iOS Settings. Falls back to English when your system language is not supported."))
                }
            }
            .navigationTitle(lang.tr("Language"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(lang.tr("Done")) { dismiss() }
                }
            }
        }
    }
}
