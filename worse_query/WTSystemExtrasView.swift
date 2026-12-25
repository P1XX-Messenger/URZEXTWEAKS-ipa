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
        .confirmationDialog(wtLang.tr("✅ Animation Speed Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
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
        .confirmationDialog(wtLang.tr("✅ SpringBoard Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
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

// MARK: - Custom Resolution page (v9.0)

struct WTResolutionView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @ObservedObject private var manager = ResolutionManager.shared
    @State private var customWidth = ""
    @State private var customHeight = ""
    @State private var showRespringChoice = false
    @State private var failure: String?

    var body: some View {
        WTGlassPage {
            WTPageHeader(
                kicker: "URZEXTWEAKS • RESOLUTION",
                title: wtLang.tr("Custom Resolution"),
                subtitle: wtLang.tr("Change the display canvas size — more room on the screen or a larger interface.")
            )
            .wtMenuTopDropIn()

            WTSectionCard {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.red)
                        Text(wtLang.tr("HIGH RISK"))
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.red)
                    }
                    Text(wtLang.tr("Writes canvas_width and canvas_height into com.apple.iokit.IOMobileGraphicsFamily.plist. Restore Default puts the native canvas back."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(wtLang.tr("After applying, respring or restart. On a wrong value the screen can look stretched until you restore the default."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if manager.isReady {
                WTSectionCard(header: wtLang.tr("Canvas"), headerIcon: "rectangle.dashed", footer: wtLang.tr("Respring or restart to see the change.")) {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("\(manager.currentWidth) × \(manager.currentHeight)")
                            .font(.subheadline.monospacedDigit().weight(.semibold))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                        Divider().padding(.leading, 14)
                        ForEach(ResolutionManager.presets) { preset in
                            presetRow(preset)
                            Divider().padding(.leading, 14)
                        }
                        customSizeRow
                    }
                }

                WTSectionCard {
                    Button {
                        SoundEffects.playTap()
                        if let error = manager.restoreDefault() {
                            failure = error
                        } else {
                            showRespringChoice = true
                        }
                    } label: {
                        Text(wtLang.tr("Restore Default"))
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(wtLang.tr(manager.note.isEmpty ? "The preferences file could not be read." : manager.note))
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
        .navigationTitle(wtLang.tr("Custom Resolution"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !manager.isReady {
                manager.load()
            }
            customWidth = "\(manager.currentWidth)"
            customHeight = "\(manager.currentHeight)"
        }
        .confirmationDialog(wtLang.tr("✅ Resolution Updated"), isPresented: $showRespringChoice, titleVisibility: .visible) {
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

    private func presetRow(_ preset: ResolutionManager.Preset) -> some View {
        let size = manager.presetSize(preset)
        let isCurrent = manager.currentWidth == size.width && manager.currentHeight == size.height
        return Button {
            SoundEffects.playTap()
            apply(size.width, size.height)
        } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(wtLang.tr(preset.title))
                        .font(.subheadline)
                    Text("\(size.width) × \(size.height) — \(wtLang.tr(preset.detail))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                if isCurrent {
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

    private var customSizeRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(wtLang.tr("Custom size"))
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 10) {
                TextField(wtLang.tr("Width"), text: $customWidth)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
                Text("×")
                    .foregroundStyle(.secondary)
                TextField(wtLang.tr("Height"), text: $customHeight)
                    .keyboardType(.numberPad)
                    .textFieldStyle(.roundedBorder)
            }
            Button {
                SoundEffects.playTap()
                guard let width = Int(customWidth), let height = Int(customHeight) else {
                    failure = wtLang.tr("Enter a width and a height.")
                    return
                }
                apply(width, height)
            } label: {
                Text(wtLang.tr("Apply Custom Size"))
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.borderedProminent)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private func apply(_ width: Int, _ height: Int) {
        if let error = manager.apply(width: width, height: height) {
            failure = error
        } else {
            showRespringChoice = true
        }
    }
}
