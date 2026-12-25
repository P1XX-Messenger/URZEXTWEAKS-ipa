import SwiftUI

// MARK: - iOS 18 icon pack menu (WebClip, partial restore)
// from Cowabunga Lite source (leminlimez, GPL-3.0) — see

// MARK: - Shared warning + credit card

/// both GPL-3.0), iOS support, partial-restore + Find My
struct IconPackWarningCard: View {
    @EnvironmentObject private var wtLang: WTLangStore

    private var isIOS27: Bool { ThermalDILock.iosMajor == 27 }

    var body: some View {
        WTSectionCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.red)
                    Text(wtLang.tr("HIGH RISK"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.red)
                }
                Text(wtLang.tr("Method by Cowabunga Lite (leminlimez) — GPL-3.0"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("Icons by catwithabaloon — GPL-3.0"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("Supports iOS 17.0 to iOS 27.3 developer beta 1."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("This feature uses a partial restore. Your iPhone needs a pairing file and a VPN tunnel (from your VPN app)."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("Find My must be turned off to use this feature."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("TURN OFF ENCRYPT BACKUP WITH ITUNES & TURN OFF FIND MY"))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.yellow)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("Only normal iPhones can use this feature"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(wtLang.tr("After applying, restart your iPhone manually — a respring is not enough."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                if isIOS27 {
                    Divider()
                    Text(wtLang.tr("IOS 27 WILL DELETE YOUR PHOTOS AND VIDEOS. MAKE SURE YOU HAVE BACKED UP IN THE BACKUP PHOTOS AND VIDEOS MENU."))
                        .font(.subheadline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("ON IOS 27 YOUR IPHONE WILL ENTER A GREY LOCK SCREEN. SWIPE UP, ENTER YOUR PASSCODE, AND YOUR IPHONE WILL ENTER RESTORE MODE AS SHOWN IN THE PICTURE."))
                        .font(.subheadline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Divider()
                    Text(wtLang.tr("No photo or video backup is needed for this feature."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}

// MARK: - Apply section (partial restore run)

/// progress, and result. (no quota).
struct IconPackApplySection: View {
    @EnvironmentObject private var wtLang: WTLangStore
    let selectedApps: [IconPackApp]
    let hideDisplayNames: Bool
    let asAppClips: Bool
    @State private var transport = TransportGate.check()
    @State private var showConfirm = false
    @State private var isRunning = false
    @State private var progressText: String?
    @State private var resultMessage: String?
    @State private var resultIsError = false

    private var canApply: Bool {
        !selectedApps.isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !transport.isReady {
                TransportGateCard(status: transport) {
                    transport = TransportGate.check()
                }
            }

            Button(wtLang.tr("Apply")) {
                SoundEffects.playTap()
                showConfirm = true
            }
            .buttonStyle(.borderedProminent)
            .disabled(isRunning || !transport.isReady || !canApply)

            if isRunning {
                ProgressView()
                if let progressText {
                    Text(progressText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            if let resultMessage {
                Text(resultMessage)
                    .font(.caption)
                    .foregroundStyle(resultIsError ? .red : .secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .alert(wtLang.tr("HIGH RISK"), isPresented: $showConfirm) {
            Button(wtLang.tr("Cancel"), role: .cancel) {}
            Button(wtLang.tr("Apply"), role: .destructive) { runRestore() }
        } message: {
            Text(wtLang.tr("This feature uses a partial restore. Your iPhone needs a pairing file and a VPN tunnel (from your VPN app)."))
        }
    }

    private func runRestore() {
        guard !isRunning else { return }
        isRunning = true
        resultMessage = nil
        progressText = wtLang.tr("Restoring…")
        let apps = selectedApps
        let hideNames = hideDisplayNames
        let appClips = asAppClips
        DispatchQueue.global(qos: .userInitiated).async {
            let result = WSWebClipRestoreRunner.run(
                apps: apps,
                hideDisplayNames: hideNames,
                asAppClips: appClips,
                progress: { _, _, filesDone, stage in
                    Task { @MainActor in
                        progressText = stage.isEmpty
                            ? wtLang.tr("Restoring…")
                            : "\(wtLang.tr("Restoring…")) \(stage) (\(filesDone))"
                    }
                },
                log: { line in
                    print("[IconPack] restore: \(line)")
                }
            )
            Task { @MainActor in
                isRunning = false
                progressText = nil
                switch result {
                case .success:
                    resultIsError = false
                    resultMessage = wtLang.tr("Your iPhone will restart after the restore. Restart it manually.")
                case .failure(let error):
                    resultIsError = true
                    switch error {
                    case .message(let message): resultMessage = message
                    }
                }
            }
        }
    }
}

// MARK: - iOS 18 icon pack menu

struct IconPackView: View {
    @EnvironmentObject private var wtLang: WTLangStore

    /// Selected bundle IDs. Default: all 35 — the user
    /// deselects the apps they do not want themed.
    @State private var selectedIDs: Set<String> = Set(IconPackAssets.all.map(\.bundleID))
    @State private var hideDisplayNames = false
    @State private var asAppClips = false
    @AppStorage("wt.iconPackStyle") private var styleRaw = IconPackStyle.ios18.rawValue

    private var currentStyle: IconPackStyle {
        IconPackStyle(rawValue: styleRaw) ?? .ios18
    }

    private var selectedApps: [IconPackApp] {
        IconPackAssets.all.filter { selectedIDs.contains($0.bundleID) }
    }

    var body: some View {
        WTGlassPage {
            WTSectionCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(wtLang.tr(IconPackCredit.menuDescription))
                        .font(.subheadline)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr(IconPackCredit.provenanceNote))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .wtMenuTopDropIn()

            WTSectionCard {
                IconPackBeforeAfterView()
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }

            IconPackWarningCard()

            // Cowabunga toggles.
            WTSectionCard {
                VStack(alignment: .leading, spacing: 0) {
                    Toggle(wtLang.tr("Hide Display Names"), isOn: $hideDisplayNames)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    Toggle(wtLang.tr("As App Clips"), isOn: $asAppClips)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                    Text(wtLang.tr("As App Clips marks the bookmarks as App Clips instead of WebClips."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                }
            }

            // Icon style: the bundled artwork, or the iOS 6 gloss.
            WTSectionCard(header: wtLang.tr("Icon Style"), headerIcon: "paintbrush") {
                VStack(alignment: .leading, spacing: 8) {
                    Picker(wtLang.tr("Icon Style"), selection: $styleRaw) {
                        Text(wtLang.tr("iOS 18 Icons")).tag(IconPackStyle.ios18.rawValue)
                        Text(wtLang.tr("iOS 6 Style")).tag(IconPackStyle.ios6.rawValue)
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 14)
                    Text(wtLang.tr("iOS 6 Style adds the old glossy highlight and a rounded bezel to the icons."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                }
                .padding(.top, 12)
            }

            // App list with selection + icon previews.
            WTSectionCard {
                VStack(alignment: .leading, spacing: 0) {
                    HStack {
                        Text(wtLang.tr("Select the apps to theme."))
                            .font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Text(wtLang.tr("%d selected", selectedIDs.count))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    HStack(spacing: 12) {
                        Button(wtLang.tr("Select all")) {
                            SoundEffects.playTap()
                            selectedIDs = Set(IconPackAssets.all.map(\.bundleID))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        Button(wtLang.tr("Deselect all")) {
                            SoundEffects.playTap()
                            selectedIDs = []
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(Color.accentColor)
                        Spacer(minLength: 0)
                    }
                    .font(.subheadline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    Divider().padding(.leading, 14)
                    ForEach(IconPackAssets.all) { app in
                        appRow(app)
                        if app.bundleID != IconPackAssets.all.last?.bundleID {
                            Divider().padding(.leading, 14)
                        }
                    }
                }
            }

            // Removal is NOT offered: unverified (research §9.4).
            WTSectionCard {
                Text(wtLang.tr("Removing the themed icons is not available yet — it needs a device test first."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }

            WTSectionCard {
                IconPackApplySection(
                    selectedApps: selectedApps,
                    hideDisplayNames: hideDisplayNames,
                    asAppClips: asAppClips
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .navigationTitle(wtLang.tr("iOS 18 Icon Pack"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private func appRow(_ app: IconPackApp) -> some View {
        Button {
            SoundEffects.playTap()
            if selectedIDs.contains(app.bundleID) {
                selectedIDs.remove(app.bundleID)
            } else {
                selectedIDs.insert(app.bundleID)
            }
        } label: {
            HStack(spacing: 10) {
                if let preview = IconPackStyle.styledImage(for: app, style: currentStyle) {
                    Image(uiImage: preview)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Image(systemName: "app.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 44, height: 44)
                        .foregroundStyle(.secondary)
                }
                Text(app.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: selectedIDs.contains(app.bundleID) ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(selectedIDs.contains(app.bundleID) ? Color.accentColor : .secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
