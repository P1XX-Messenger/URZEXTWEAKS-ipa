import SwiftUI

// MARK: - Liquid Glass page

struct WTLiquidGlassView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject private var manager = LiquidGlassManager.shared
    @State private var showRespringChoice = false
    @State private var failure: String?

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • LIQUID GLASS",
                title: wtLang.tr("Liquid Glass"),
                subtitle: wtLang.tr("Turn Liquid Glass effects off or soften them. Respring to apply.")
            )
            .wtMenuTopDropIn()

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
        .alert(wtLang.tr("Notice"), isPresented: Binding(
            get: { failure != nil },
            set: { if !$0 { failure = nil } }
        )) {
            Button(wtLang.tr("OK")) { failure = nil }
        } message: {
            Text(failure ?? "")
        }
    }
}
