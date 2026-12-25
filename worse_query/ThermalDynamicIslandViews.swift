import SwiftUI
import UniformTypeIdentifiers

// MARK: - Disable Thermal / Enable Thermal / Disable Dynamic Island menus

// MARK: - Shared warning card

struct ThermalDIWarningCard: View {
    @EnvironmentObject private var wtLang: WTLangStore

    var extraCaveats: [String] = []

    var showEncryptWarning = false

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
                if showEncryptWarning {
                    Text(wtLang.tr("TURN OFF ENCRYPT BACKUP WITH ITUNES & TURN OFF FIND MY"))
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.yellow)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("Only normal iPhones can use this feature"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(wtLang.tr("After applying, restart your iPhone manually — a respring is not enough."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                ForEach(extraCaveats, id: \.self) { caveat in
                    Text(caveat)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if isIOS27 {
                    Divider()
                    Text(wtLang.tr("IOS 27 WILL DELETE YOUR PHOTOS AND VIDEOS. MAKE SURE YOU HAVE BACKED UP IN THE BACKUP PHOTOS AND VIDEOS MENU."))
                        .font(.subheadline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("ON IOS 27 YOUR IPHONE WILL ENTER A GREY LOCK SCREEN. SWIPE UP, ENTER YOUR PASSCODE, AND YOUR IPHONE WILL ENTER RESTORE MODE AS SHOWN IN THE PICTURE."))
                        .font(.subheadline.weight(.bold))
                        .fixedSize(horizontal: false, vertical: true)
                    RestoreModeInDynamicIslandFrame()
                        .frame(maxWidth: 180)
                        .frame(maxWidth: .infinity, alignment: .center)
                } else {
                    Divider()
                    Text(wtLang.tr("On iOS 17, iOS 18 and iOS 26 you do not need to back up your photos and videos."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("Photo backup is only required on iOS 27."))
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

// MARK: - Shared lock boxes (Disable Thermal + Disable Dynamic Island)

struct ThermalDILockBoxesView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject var lockStore: ThermalDILockStore
    @State private var showPhotoBackup = false
    @State private var isCapturingThermal = false
    @State private var thermalMessage: String?
    @State private var shareZipURL: URL?
    @State private var showThermalImporter = false

    var body: some View {
        WTSectionCard {
            VStack(alignment: .leading, spacing: 0) {
                if ThermalDILock.requiresPhotoBackup {
                    lockBox(
                        titleKey: "Backup Photos & Videos",
                        systemImage: "photo",
                        state: ThermalDILock.photoBoxState,
                        detail: lockStore.photoCount > 0
                            ? "\(lockStore.photoCount) • \(wtLang.tr("Photos & videos backed up"))"
                            : wtLang.tr("Back up at least 1 photo or video to unlock")
                    ) {
                        SoundEffects.playTap()
                        showPhotoBackup = true
                    }
                    Divider().padding(.leading, 14)
                }
                lockBox(
                    titleKey: "Backup Thermal",
                    systemImage: "thermometer",
                    state: ThermalDILock.thermalBoxState,
                    detail: ThermalDILock.thermalBackupDone
                        ? (thermalStateUnreadable
                            ? wtLang.tr("Thermal state unreadable — Apply writes a fresh file")
                            : wtLang.tr("Thermal backup complete"))
                        : ThermalDILock.requiresThermalBackup
                            ? wtLang.tr("Thermal backup required to unlock")
                            : wtLang.tr("Back up before Apply")
                ) {
                    SoundEffects.playTap()
                    captureThermal()
                }
                if let thermalMessage {
                    Text(thermalMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                }
                Divider().padding(.leading, 14)
                if let shareZipURL {
                    ShareLink(item: shareZipURL) {
                        Label(wtLang.tr("Share Thermal Backup"), systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 14)
                } else {
                    Button {
                        SoundEffects.playTap()
                        shareZipURL = ThermalBackupStore.exportZip()
                        if shareZipURL == nil {
                            thermalMessage = wtLang.tr("Could not create the Thermal backup file.")
                        }
                    } label: {
                        Label(wtLang.tr("Create Thermal Backup File"), systemImage: "square.and.arrow.up")
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!ThermalDILock.thermalBackupDone)
                    Divider().padding(.leading, 14)
                }
                Button {
                    SoundEffects.playTap()
                    showThermalImporter = true
                } label: {
                    Label(wtLang.tr("Import Thermal Backup…"), systemImage: "square.and.arrow.down")
                        .font(.subheadline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Text(wtLang.tr("Thermal backup saves your current thermal state so Enable Thermal can restore it later."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
            }
        }
        .sheet(isPresented: $showPhotoBackup) {
            PhotoBackupView()
                .onDisappear { lockStore.refresh() }
        }
        .fileImporter(isPresented: $showThermalImporter, allowedContentTypes: [.zip], allowsMultipleSelection: false) { result in
            switch result {
            case .success(let urls):
                guard let url = urls.first else { return }
                switch ThermalBackupStore.importZip(from: url) {
                case .success:
                    thermalMessage = wtLang.tr("Thermal backup imported.")
                    lockStore.refresh()
                case .failure(let error):
                    thermalMessage = error.message
                }
            case .failure(let error):
                thermalMessage = error.localizedDescription
            }
        }
        .disabled(isCapturingThermal)
    }

    private func lockBox(titleKey: String, systemImage: String, state: ThermalDILock.BoxState, detail: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                RowIcon(systemImage: systemImage)
                VStack(alignment: .leading, spacing: 2) {
                    Text(wtLang.tr(titleKey))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Image(systemName: stateIcon(state))
                        .foregroundStyle(stateColor(state))
                    Text(wtLang.tr(state.labelKey))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(stateColor(state))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func stateIcon(_ state: ThermalDILock.BoxState) -> String {
        switch state {
        case .locked: return "lock.fill"
        case .pending: return "clock"
        case .done: return "checkmark.circle.fill"
        }
    }

    private func stateColor(_ state: ThermalDILock.BoxState) -> Color {
        switch state {
        case .locked: return .red
        case .pending: return .orange
        case .done: return .green
        }
    }

    private func captureThermal() {
        guard !isCapturingThermal else { return }
        isCapturingThermal = true
        thermalMessage = wtLang.tr("Saving thermal backup…")
        ThermalBackupStore.capture { result in
            isCapturingThermal = false
            switch result {
            case .success(let meta):
                thermalMessage = meta.source == ThermalBackupStore.Source.unknown.rawValue
                    ? wtLang.tr("Thermal state unreadable — Apply writes a fresh file")
                    : wtLang.tr("Thermal backup complete")
                lockStore.refresh()
            case .failure(let error):
                thermalMessage = error.message
            }
        }
    }

    private var thermalStateUnreadable: Bool {
        ThermalBackupStore.metadata()?.source == ThermalBackupStore.Source.unknown.rawValue
    }
}

// MARK: - Shared apply section (partial restore run)

struct PartialRestoreApplySection: View {
    @EnvironmentObject private var wtLang: WTLangStore
    let alertTitleKey: String
    /// New-engine feature (PartialRestore26, WS*). Apply runs
    /// on the new engine (WSRestoreRunner) via this closure.
    let makeWSFeature: (() -> WSFeature)?

    init(alertTitleKey: String = "HIGH RISK", makeWSFeature: (() -> WSFeature)? = nil) {
        self.alertTitleKey = alertTitleKey
        self.makeWSFeature = makeWSFeature
    }
    @State private var transport = TransportGate.check()
    @State private var showConfirm = false
    @State private var isRunning = false
    @State private var progressText: String?
    @State private var resultMessage: String?
    @State private var resultIsError = false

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
            .disabled(isRunning || !transport.isReady)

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
        .alert(wtLang.tr(alertTitleKey), isPresented: $showConfirm) {
            Button(wtLang.tr("Cancel"), role: .cancel) {}
            Button(wtLang.tr("Apply"), role: .destructive) { runRestore() }
        } message: {
            Text(wtLang.tr("This feature uses a partial restore. Your iPhone needs a pairing file and a VPN tunnel (from your VPN app)."))
        }
    }

    private func runRestore() {
        guard !isRunning else { return }
        guard let makeWSFeature else {
            resultIsError = true
            resultMessage = "This menu has no restore feature configured — please report this as a bug."
            return
        }
        isRunning = true
        resultMessage = nil
        progressText = wtLang.tr("Restoring…")
        let wsFeature = makeWSFeature()
        DispatchQueue.global(qos: .userInitiated).async {
            let result = WSRestoreRunner.run(
                feature: wsFeature,
                progress: { _, _, filesDone, stage in
                    Task { @MainActor in
                        progressText = stage.isEmpty
                            ? wtLang.tr("Restoring…")
                            : "\(wtLang.tr("Restoring…")) \(stage) (\(filesDone))"
                    }
                },
                log: { line in
                    print("[ThermalDI] restore: \(line)")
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

// MARK: - Disable Thermal menu

struct DisableThermalView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @StateObject private var lockStore = WSFeatureLockStore()

    var body: some View {
        WTGlassPage {
            ThermalDIWarningCard(extraCaveats: [
                wtLang.tr("Disabling thermal protection can make your iPhone overheat. Use it at your own risk."),
                wtLang.tr("Overheating is bad for the IC (the chip) and can damage it permanently."),
                wtLang.tr("After disabling thermal protection, battery may show as an unknown part in Settings."),
            ], showEncryptWarning: true)
            .wtMenuTopDropIn()

            if WSFeatureLock.requiresPhotoBackup {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: lockStore.unlocked ? "lock.open.fill" : "lock.fill")
                                .foregroundStyle(lockStore.unlocked ? .green : .red)
                            Text(lockStore.unlocked
                                 ? wtLang.tr("Unlocked")
                                 : wtLang.tr("Disable Thermal is locked"))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }
            WSPhotoBackupBoxView(lockStore: lockStore)

            WTSectionCard {
                PartialRestoreApplySection(
                    makeWSFeature: { WSDisableThermalFeature() }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .disabled(!lockStore.unlocked)
            }
        }
        .navigationTitle(wtLang.tr("Disable Thermal"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { lockStore.refresh() }
    }
}

// MARK: - Enable Thermal menu (revert)

struct EnableThermalView: View {
    @EnvironmentObject private var wtLang: WTLangStore

    var body: some View {
        WTGlassPage {
            ThermalDIWarningCard(extraCaveats: [
                wtLang.tr("Enable Thermal removes the thermal key from the current file, turning the thermal monitor back on."),
            ])
            .wtMenuTopDropIn()

            WTSectionCard {
                PartialRestoreApplySection(
                    makeWSFeature: { WSEnableThermalFeature() }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .navigationTitle(wtLang.tr("Enable Thermal"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Disable Dynamic Island menu

struct DisableDynamicIslandView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @StateObject private var lockStore = ThermalDILockStore()

    var body: some View {
        WTGlassPage {
            ThermalDIWarningCard()
            .wtMenuTopDropIn()

            if ThermalDILock.requiresPhotoBackup || ThermalDILock.requiresThermalBackup {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 8) {
                            Image(systemName: lockStore.unlocked ? "lock.open.fill" : "lock.fill")
                                .foregroundStyle(lockStore.unlocked ? .green : .red)
                            Text(lockStore.unlocked
                                 ? wtLang.tr("Unlocked")
                                 : wtLang.tr("Disable Dynamic Island is locked"))
                                .font(.subheadline.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
                ThermalDILockBoxesView(lockStore: lockStore)
            }

            WTSectionCard {
                PartialRestoreApplySection(
                    makeWSFeature: { WSDisableDynamicIslandFeature() }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .disabled(!lockStore.unlocked)
            }

            WTSectionCard {
                Text(wtLang.tr("To enable Dynamic Island again, go to the Tweaks menu."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
            }
        }
        .navigationTitle(wtLang.tr("Disable Dynamic Island"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { lockStore.refresh() }
    }
}

// MARK: - Enable Dynamic Island menu (v10.5)

struct EnableDynamicIslandView: View {
    @EnvironmentObject private var wtLang: WTLangStore

    var body: some View {
        WTGlassPage {
            ThermalDIWarningCard(extraCaveats: [
                wtLang.tr("Enable Dynamic Island turns the Dynamic Island back on after it was disabled."),
            ])
            .wtMenuTopDropIn()

            WTSectionCard {
                PartialRestoreApplySection(
                    makeWSFeature: { WSEnableDynamicIslandFeature() }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .navigationTitle(wtLang.tr("Enable Dynamic Island"))
        .navigationBarTitleDisplayMode(.inline)
    }
}
