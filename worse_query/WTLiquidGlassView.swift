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
                header: wtLang.tr("Interactive preview"),
                headerIcon: "hand.tap",
                footer: wtLang.tr("Tap the buttons — the preview follows the switches.")
            ) {
                WTLiquidGlassPreview(
                    glass: !manager.totalApplied && !(manager.states["com.apple.SwiftUI.DisableSolarium"] ?? false),
                    refraction: !manager.totalApplied && !(manager.states["SolariumDisableOuterRefraction"] ?? false),
                    specular: !manager.totalApplied && !(manager.states["SBDisableSpecularEverywhereUsingLSSAssertion"] ?? false),
                    glassDock: !manager.totalApplied && !(manager.states["SBDisableGlassDock"] ?? false)
                )
                .padding(14)
            }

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

// MARK: - Interactive preview

/// A small Lock Screen mock: the bottom buttons and the clock follow the
/// switches (glass vs. flat grey, refraction ring, specular highlight) and
/// the buttons in it can be tapped.
private struct WTLiquidGlassPreview: View {
    let glass: Bool
    let refraction: Bool
    let specular: Bool
    let glassDock: Bool
    @State private var pressed: Int?

    var body: some View {
        ZStack {
            // Wallpaper stand-in: simple blurred colour shapes, no photo needed.
            ZStack {
                Color(.systemTeal).opacity(0.55)
                Circle()
                    .fill(Color(.systemYellow).opacity(0.85))
                    .frame(width: 70, height: 70)
                    .offset(x: 70, y: -70)
                    .blur(radius: 18)
                Circle()
                    .fill(Color(.systemBlue).opacity(0.6))
                    .frame(width: 170, height: 170)
                    .offset(x: -80, y: 95)
                    .blur(radius: 26)
            }

            VStack(spacing: 0) {
                Text("9:41")
                    .font(.system(size: 56, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
                    .padding(.top, 24)

                Spacer()

                HStack(spacing: 96) {
                    previewButton(index: 0, symbol: "flashlight.off.fill")
                    previewButton(index: 1, symbol: "camera.fill")
                }
                .padding(.bottom, 20)
            }
        }
        .frame(height: 230)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 1)
        )
    }

    private func previewButton(index: Int, symbol: String) -> some View {
        let flat = !glass || !glassDock
        return Button {
            SoundEffects.playTap()
            pressed = index
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                if pressed == index { pressed = nil }
            }
        } label: {
            ZStack {
                if flat {
                    Circle().fill(Color(.systemGray3))
                } else {
                    Circle().fill(.ultraThinMaterial)
                    if refraction {
                        Circle().strokeBorder(Color.white.opacity(0.4), lineWidth: 2)
                    }
                    if specular {
                        Circle()
                            .trim(from: 0.06, to: 0.34)
                            .stroke(Color.white.opacity(0.75), style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    }
                }
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(flat ? Color.secondary : Color.white)
            }
            .frame(width: 54, height: 54)
            .scaleEffect(pressed == index ? 0.88 : 1)
            .animation(.easeInOut(duration: 0.18), value: pressed)
        }
        .buttonStyle(.plain)
    }
}
