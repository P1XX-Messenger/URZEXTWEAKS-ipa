import SwiftUI

// MARK: - Liquid Glass page

struct WTLiquidGlassView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject private var manager = LiquidGlassManager.shared
    @State private var showRespringChoice = false
    @State private var failure: String?
    @State private var confirmAction: ConfirmAction?
    @AppStorage("wt.liquidGlass.solidGrey") private var solidGrey = false

    private enum ConfirmAction: Equatable {
        case turnOff
        case restore
    }

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • LIQUID GLASS",
                title: wtLang.tr("Liquid Glass"),
                subtitle: wtLang.tr("Turn Liquid Glass effects off or soften them. Respring to apply.")
            )
            .wtMenuTopDropIn()

            WTSectionCard(
                header: wtLang.tr("Total removal"),
                headerIcon: "nosign",
                footer: wtLang.tr("Writes the glass flags and the Solarium feature flags, then needs a respring.")
            ) {
                VStack(alignment: .leading, spacing: 0) {
                    if manager.totalApplied {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text(wtLang.tr("Liquid Glass is off everywhere"))
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 12)
                    }
                    Text(wtLang.tr("Turns Liquid Glass off system-wide on iOS 26 and iOS 27: no refraction and no highlights — glass elements fall back to the classic look."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    Divider().padding(.leading, 14)
                    Toggle(isOn: $solidGrey) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wtLang.tr("Solid grey backgrounds (Reduce Transparency)"))
                                .font(.subheadline)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(wtLang.tr("Also turns on Reduce Transparency, so every material — glass or not — becomes opaque grey. Leave it off to keep the normal blur."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    Button {
                        SoundEffects.playTap()
                        confirmAction = .turnOff
                    } label: {
                        Text(wtLang.tr("Turn off Liquid Glass everywhere"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Divider().padding(.leading, 14)
                    Button {
                        SoundEffects.playTap()
                        confirmAction = .restore
                    } label: {
                        Text(wtLang.tr("Restore Liquid Glass"))
                            .font(.subheadline)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }

            if manager.isReady {
                WTSectionCard(header: wtLang.tr("Liquid Glass"), headerIcon: "sparkles.rectangle.stack", footer: wtLang.tr("Respring or restart to see the change.")) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(LiquidGlassManager.items.enumerated()), id: \.element.id) { index, item in
                            if index > 0 {
                                Divider().padding(.leading, 14)
                            }
                            Toggle(isOn: Binding(
                                get: { manager.states[item.id] ?? false },
                                set: { newValue in
                                    SoundEffects.playTap()
                                    manager.set(item, on: newValue)
                                }
                            )) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(wtLang.tr(item.title))
                                        .font(.subheadline)
                                        .fixedSize(horizontal: false, vertical: true)
                                    Text(wtLang.tr(item.detail))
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

                if manager.dirty {
                    WTSectionCard {
                        Button {
                            SoundEffects.playTap()
                            if let error = manager.apply() {
                                failure = error
                            } else {
                                showRespringChoice = true
                            }
                        } label: {
                            Text(wtLang.tr("Apply"))
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            } else {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(wtLang.tr(manager.note.isEmpty ? "The global preferences file could not be read." : manager.note))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Button {
                            SoundEffects.playTap()
                            manager.load()
                        } label: {
                            Text(wtLang.tr("Reload"))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
            }
        }
        .navigationTitle(wtLang.tr("Liquid Glass"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !manager.isReady {
                manager.load()
            }
        }
        .confirmationDialog(wtLang.tr("Liquid Glass Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
            Button(wtLang.tr("Respring")) { RespringCenter.shared.trigger() }
            Button(wtLang.tr("Later"), role: .cancel) { }
        } message: {
            Text(wtLang.tr("Respring or restart to see the change."))
        }
        .confirmationDialog(
            confirmAction == .restore
                ? wtLang.tr("Restore Liquid Glass?")
                : wtLang.tr("Turn off Liquid Glass everywhere?"),
            isPresented: Binding(
                get: { confirmAction != nil },
                set: { if !$0 { confirmAction = nil } }
            ),
            titleVisibility: .visible
        ) {
            if confirmAction == .restore {
                Button(wtLang.tr("Restore"), role: .destructive) {
                    if let error = manager.restoreGlassEverywhere() {
                        failure = error
                    } else {
                        scheduleRespringChoice()
                    }
                }
            } else {
                Button(wtLang.tr("Turn off"), role: .destructive) {
                    if let error = manager.removeGlassEverywhere(reduceTransparency: solidGrey) {
                        failure = error
                    } else {
                        scheduleRespringChoice()
                    }
                }
            }
            Button(wtLang.tr("Cancel"), role: .cancel) { confirmAction = nil }
        } message: {
            Text(confirmAction == .restore
                 ? wtLang.tr("Puts the previous glass settings back. Respring or restart to apply.")
                 : wtLang.tr("All glass effects and the Solarium feature flags will be written. Respring or restart to apply."))
        }
        .alert(wtLang.tr("Notice"), isPresented: Binding(
            get: { failure != nil },
            set: { if !$0 { failure = nil } }
        )) {
            Button(wtLang.tr("OK")) { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }

    /// Closes the confirmation dialog first, then asks about the respring
    /// once the dialog has gone.
    private func scheduleRespringChoice() {
        confirmAction = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
            showRespringChoice = true
        }
    }
}
