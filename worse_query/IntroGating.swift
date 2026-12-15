import SwiftUI

// MARK: - Intro gating

struct IntroGatingView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject var manager: GestaltManager = .shared

    /// Called when setup is complete.
    let onComplete: () -> Void

    @State private var appeared = false
    @State private var isCapturingThermal = false
    @State private var thermalMessage: String?

    private enum Step {
        case gestalt, thermal
    }

    private enum StepState {
        case done, current, locked
    }

    /// Done when ANY MobileGestalt snapshot exists — the
    /// Original (seeded by the first successful load) or a
    /// manual / after-Apply one. Same data the Backup tab
    /// lists.
    private var gestaltDone: Bool {
        manager.originalSnapshot != nil || !manager.otherSnapshots.isEmpty
    }

    /// The newest Gestalt backup's date, for the done row.
    private var gestaltBackupDate: Date? {
        manager.originalSnapshot?.date ?? manager.otherSnapshots.first?.date
    }

    /// Same existence check the Disable Thermal lock uses.
    private var thermalDone: Bool { ThermalBackupStore.hasBackup }

    // Backups block onboarding only on iOS 27.
    private var requiresBackupLock: Bool { ThermalDILock.iosMajor == 27 }

    private var allDone: Bool {
        (!requiresBackupLock || gestaltDone) &&
        (!requiresBackupLock || thermalDone)
    }

    private func state(of step: Step) -> StepState {
        switch step {
        case .gestalt:
            return gestaltDone ? .done : .current
        case .thermal:
            if thermalDone { return .done }
            // On iOS 17/18/26 the thermal row is optional,
            // not locked behind step 1 — it stays tappable.
            return (gestaltDone || !requiresBackupLock) ? .current : .locked
        }
    }

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "WORKTWEAKS • SETUP",
                title: wtLang.tr("Before You Start"),
                subtitle: wtLang.tr("Back up MobileGestalt and Thermal first, so you can always restore.")
            )
            .introLiquidDrop(isActive: appeared)

            WTSectionCard(
                header: wtLang.tr("Setup"),
                headerIcon: "checklist",
                footer: wtLang.tr("Backups stay on this iPhone. You only do this once.")
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    gestaltRow
                        .introLiquidDrop(isActive: appeared, delay: 0.08)
                    Divider().padding(.leading, 14)
                    thermalRow
                        .introLiquidDrop(isActive: appeared, delay: 0.16)
                    if let thermalMessage {
                        Text(thermalMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                    }
                }
            }

            Button {
                SoundEffects.playTap()
                onComplete()
            } label: {
                HStack(spacing: 8) {
                    Text(wtLang.tr("Get Started"))
                    Image(systemName: "arrow.right")
                        .font(.headline)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 15)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(!allDone)
            .opacity(allDone ? 1 : 0.45)
            .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
            .introLiquidDrop(isActive: appeared, delay: 0.32)
        }
        .animation(.introLiquid, value: gestaltDone)
        .animation(.introLiquid, value: thermalDone)
        .animation(.introLiquid, value: manager.isLoading)
        .animation(.introLiquid, value: isCapturingThermal)
        .animation(.introLiquid, value: thermalMessage != nil)
        .onAppear {
            withAnimation(.introLiquid) { appeared = true }
            // The intro is the first thing that needs the
            // Gestalt state, so load it now — but WITHOUT
            // seeding the Original snapshot (item 20): load()
            // here only CHECKS whether a backup already exists
            // (refreshSnapshots reads the snapshots on disk).
            // The backup itself is created only when the user
            // taps the "+" button in step 1. RootView calls
            // load() again with the default once the intro
            // completes, and that call seeds the Original if
            // it is still missing.
            manager.load(seedOriginalSnapshot: false)
            manager.refreshSnapshots()
        }
    }

    // MARK: - Step 1: back up Mobile Gestalt
    //
    // The Backup tab's "Back Up Now", inlined as a row: the
    // same manager.createManualSnapshot() call. The row
    // itself is NOT a button — the big circular "+" button
    // on the right is the ONLY thing that creates the backup
    // (item 20: no auto-creation on entering the step, no
    // auto-complete from load()). Once a snapshot exists the
    // "+" is replaced by the done check with the backup date,
    // and no duplicate backup is forced.

    private var gestaltRow: some View {
        HStack(spacing: 10) {
            RowIcon(systemImage: "externaldrive.badge.timemachine")
            VStack(alignment: .leading, spacing: 2) {
                Text(wtLang.tr("Backup Mobile Gestalt"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                if gestaltDone, let date = gestaltBackupDate {
                    Text("\(wtLang.tr("Backup done")) • \(date.formatted(date: .abbreviated, time: .shortened))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if manager.isLoading {
                    Text(wtLang.tr("Loading…"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if let error = manager.lastError {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(wtLang.tr("Save a snapshot of your tweaks so you can restore them later."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            gestaltTrailing
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(wtLang.tr("Backup Mobile Gestalt"))
    }

    /// The step-1 trailing: a big circular "+" while the step
    /// is current (the only backup trigger), a spinner while
    /// loading, the green done check once a snapshot exists.
    private var gestaltTrailing: some View {
        Group {
            if gestaltDone {
                stateTrailing(for: .gestalt)
            } else if manager.isLoading {
                ProgressView()
                    .controlSize(.small)
            } else {
                Button {
                    SoundEffects.playTap()
                    manager.createManualSnapshot()
                } label: {
                    Image(systemName: "plus")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(wtLang.theme.accent, in: Circle())
                        .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(wtLang.tr("Back Up Now"))
            }
        }
    }

    // MARK: - Step 2: back up Thermal
    //
    // The Disable Thermal lock flow's thermal box, inlined
    // as a row: the same ThermalBackupStore.capture call
    // ThermalDILockBoxesView makes, with the same strings.
    // The lock's own "done" is the metadata file existing,
    // so a backup from an earlier session counts here too.

    private var thermalRow: some View {
        Button {
            SoundEffects.playTap()
            captureThermal()
        } label: {
            HStack(spacing: 10) {
                RowIcon(systemImage: "thermometer")
                VStack(alignment: .leading, spacing: 2) {
                    Text(wtLang.tr("Backup Thermal"))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(thermalDone
                         ? wtLang.tr("Thermal backup complete")
                         : wtLang.tr("Thermal backup saves your current thermal state so Enable Thermal can restore it later."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                stateTrailing(for: .thermal)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(state(of: .thermal) != .current || isCapturingThermal)
        .accessibilityLabel(wtLang.tr("Backup Thermal"))
    }

    /// Same capture as ThermalDILockBoxesView.captureThermal.
    private func captureThermal() {
        guard !isCapturingThermal else { return }
        isCapturingThermal = true
        thermalMessage = wtLang.tr("Saving thermal backup…")
        ThermalBackupStore.capture { result in
            isCapturingThermal = false
            switch result {
            case .success:
                thermalMessage = wtLang.tr("Thermal backup complete")
            case .failure(let error):
                thermalMessage = error.message
            }
        }
    }

    // MARK: - Step state trailing

    private func stateTrailing(for step: Step) -> some View {
        Group {
            switch state(of: step) {
            case .done:
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text(wtLang.tr("Backup done"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.green)
                }
            case .current:
                if step == .gestalt && manager.isLoading {
                    ProgressView()
                        .controlSize(.small)
                } else if step == .thermal && isCapturingThermal {
                    ProgressView()
                        .controlSize(.small)
                } else {
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            case .locked:
                Image(systemName: "lock.fill")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
