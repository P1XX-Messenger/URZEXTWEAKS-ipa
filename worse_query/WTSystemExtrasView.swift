import SwiftUI

// MARK: - Animation Speed page (v9.0.1 / v10.0)

struct WTAnimationSpeedView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject private var manager = AnimationSpeedManager.shared
    @State private var selected = "normal"
    @State private var reduceMotion = false
    @State private var showRespringChoice = false
    @State private var failure: String?

    private var hasChanges: Bool {
        manager.isReady && (selected != manager.selectedSpeed || reduceMotion != manager.reduceMotion)
    }

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • ANIMATION SPEED",
                title: wtLang.tr("Animation Speed"),
                subtitle: wtLang.tr("Make app open and close animations faster, and switch Reduce Motion on.")
            )
            .wtMenuTopDropIn()

            if manager.isReady {
                WTSectionCard(header: wtLang.tr("Speed"), headerIcon: "speedometer", footer: wtLang.tr("Respring or restart to see the change.")) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(AnimationSpeedManager.speeds.enumerated()), id: \.element.id) { index, speed in
                            if index > 0 {
                                Divider().padding(.leading, 14)
                            }
                            Button {
                                SoundEffects.playTap()
                                selected = speed.id
                            } label: {
                                HStack(spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(wtLang.tr(speed.title))
                                            .font(.subheadline)
                                        Text(wtLang.tr(speed.detail))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                    Spacer(minLength: 0)
                                    if selected == speed.id {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        Divider().padding(.leading, 14)
                        Toggle(isOn: $reduceMotion) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(wtLang.tr("Reduce Motion"))
                                    .font(.subheadline)
                                Text(wtLang.tr("Replaces some animations with fades — the same switch as Accessibility."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
                    }
                }

                if hasChanges {
                    WTSectionCard {
                        Button {
                            SoundEffects.playTap()
                            if let error = manager.apply(speedID: selected, reduceMotion: reduceMotion) {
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
                            selected = manager.selectedSpeed
                            reduceMotion = manager.reduceMotion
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
        .navigationTitle(wtLang.tr("Animation Speed"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !manager.isReady {
                manager.load()
            }
            selected = manager.selectedSpeed
            reduceMotion = manager.reduceMotion
        }
        .confirmationDialog(wtLang.tr("Animation Speed Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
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

// MARK: - SpringBoard & Status Bar page (v9.0)

struct WTSpringBoardPrefsView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject private var manager = SpringBoardPrefsManager.shared
    @State private var showRespringChoice = false
    @State private var failure: String?

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • SPRINGBOARD",
                title: wtLang.tr("SpringBoard & Status Bar"),
                subtitle: wtLang.tr("Each switch writes its flag to the global preferences. Respring to apply.")
            )
            .wtMenuTopDropIn()

            if manager.isReady {
                WTSectionCard(header: wtLang.tr("SpringBoard Tweaks"), headerIcon: "gearshape.2", footer: wtLang.tr("Respring or restart to see the change.")) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(SpringBoardPrefsManager.items.enumerated()), id: \.element.id) { index, item in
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
        .navigationTitle(wtLang.tr("SpringBoard & Status Bar"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !manager.isReady {
                manager.load()
            }
        }
        .confirmationDialog(wtLang.tr("SpringBoard Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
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
