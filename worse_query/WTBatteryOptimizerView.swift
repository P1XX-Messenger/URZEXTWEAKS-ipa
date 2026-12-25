import SwiftUI

// MARK: - Daemons / Battery Optimizer (v9.0 / v10.5)

struct WTBatteryOptimizerView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @State private var selected: Set<String> = []
    @State private var search = ""
    @State private var loaded = false

    private var allKeys: [String] { WSDaemonKeys.allowedKeys.sorted() }

    private var filtered: [String] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return allKeys }
        return allKeys.filter { $0.lowercased().contains(query) }
    }

    var body: some View {
        WTGlassPage {
            ThermalDIWarningCard(extraCaveats: [
                wtLang.tr("Disabling a daemon stops it from running. Pick only daemons you can live without — logging, analytics, diagnostics and similar."),
            ])
            .wtMenuTopDropIn()

            WTSectionCard(footer: wtLang.tr("The selection is written into disabled.plist together with Thermal and OTA, so they never undo each other.")) {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField(wtLang.tr("Search daemons"), text: $search)
                            .disableAutocorrection(true)
                            .textInputAutocapitalization(.never)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    HStack(spacing: 10) {
                        Button {
                            SoundEffects.playTap()
                            selected = Set(Self.suggested)
                        } label: {
                            Text(wtLang.tr("Suggested"))
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        Button {
                            SoundEffects.playTap()
                            selected.removeAll()
                        } label: {
                            Text(wtLang.tr("Clear"))
                                .font(.caption.weight(.semibold))
                        }
                        .buttonStyle(.bordered)
                        Spacer(minLength: 0)
                        Text(wtLang.tr("%d selected", selected.count))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    Divider().padding(.leading, 14)
                    ForEach(Array(filtered.enumerated()), id: \.element) { index, key in
                        if index > 0 {
                            Divider().padding(.leading, 14)
                        }
                        Toggle(isOn: Binding(
                            get: { selected.contains(key) },
                            set: { newValue in
                                SoundEffects.playTap()
                                if newValue {
                                    selected.insert(key)
                                } else {
                                    selected.remove(key)
                                }
                            }
                        )) {
                            Text(key)
                                .font(.caption.monospaced())
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                    }
                }
            }

            WTSectionCard {
                PartialRestoreApplySection(
                    makeWSFeature: { WSBatteryOptimizerFeature(selected: selected.sorted()) }
                )
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .disabled(selected.isEmpty)
            }

            if selected.isEmpty {
                WTSectionCard {
                    Text(wtLang.tr("Pick at least one daemon to disable."))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
            }
        }
        .navigationTitle(wtLang.tr("Daemons / Battery Optimizer"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard !loaded else { return }
            loaded = true
            selected = Set(WSDaemonState.batteryOn ? WSDaemonState.batterySelection : [])
        }
    }

    /// Safe, commonly disabled analytics / diagnostics daemons.
    private static let suggested: [String] = [
        "com.apple.analyticsd",
        "com.apple.analyticsd.events",
        "com.apple.wifianalyticsd",
        "com.apple.wirelessdiagnostics",
        "com.apple.feedbackd",
        "com.apple.diagnosticspushd",
        "com.apple.UsageTrackingAgent",
        "com.apple.adprivacyd",
        "com.apple.rtcreportingd",
        "com.apple.symptomsd-diag",
    ]
}
