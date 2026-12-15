import SwiftUI

// MARK: - Adnan.120hz Repository

// MARK: - Store

enum RepositoryStore {
    static let zipFileNames = [
        // Converted 3105 patches (bundleID + paths proven from
        // the decoded .3105 packages; see 3105-PATCH_GUIDE.md).
        "3105-capcut-pro",
        "3105-dazz-cam-pro",
        "3105-fimo",
        "3105-hangrong",
        "3105-iscreen",
        "3105-iscreen-appgroup",
        "3105-locket",
        "3105-pvz",
        "3105-subway-surf",
        "3105-wbf",
        "3105-widgy",
                                                                "3105-pubg-46-owen-basic-global",
        "3105-pubg-46-owen-basic-kr",
        "3105-pubg-46-owen-basic-vng",
        "3105-pubg-46-owen-basic-imobile",
        "3105-pubg-46-owen-basic-rekoo",
        "3105-pubg-free-v1-46-global",
        "3105-pubg-free-v1-46-kr",
        "3105-pubg-free-v1-46-vng",
        "3105-pubg-free-v2-global",
        "3105-pubg-free-v2-kr",
        "3105-pubg-free-v2-vng",
        "3105-mod-skin-lq-6-9",
        "3105-mod-skin-lq-14-9",
    ]

    struct Entry: Identifiable {
        let fileName: String
        let zipURL: URL
        let zipSize: Int64
        let package: LoadedDeployPackage
        var id: String { fileName }
    }

    static func loadAll() -> [Entry] {
        var entries: [Entry] = []
        for name in zipFileNames {
            guard let url = Bundle.main.url(forResource: name, withExtension: "zip") else {
                print("[Repository] missing bundled zip: \(name).zip")
                continue
            }
            let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
            switch DeployManager.loadPackage(from: url) {
            case .success(let package):
                entries.append(Entry(fileName: name, zipURL: url, zipSize: size, package: package))
            case .failure(let error):
                print("[Repository] bundled zip failed to load: \(name).zip — \(error.message)")
            }
        }
        return entries
    }

    static func installedReceipt(for entry: Entry) -> DeployReceipt? {
        DeployManager.loadHistory().first { $0.receipt.bundleID == entry.package.bundleID }?.receipt
    }

    /// Human date for a receipt timestamp (ISO8601 in the
    /// receipt; the raw string when it does not parse).
    static func displayDate(_ receipt: DeployReceipt) -> String {
        if let date = ISO8601DateFormatter().date(from: receipt.timestamp) {
            return DateFormatter.localizedString(from: date, dateStyle: .medium, timeStyle: .short)
        }
        return receipt.timestamp
    }
}

// MARK: - List

struct RepositoryView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    @State private var entries: [RepositoryStore.Entry] = []
    @State private var installedBundleIDs: Set<String> = []

    var body: some View {
        WTGlassPage {
            WTSectionCard {
                Text(wtLang.tr("Packages by Adnan.120hz — tap one to install it into its app, or save its zip in Files."))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                Divider()
                    .padding(.leading, 14)

                Link(destination: URL(string: "https://github.com/adnan120hz")!) {
                    Text(wtLang.tr("adnan120hz"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
                .buttonStyle(.plain)
            }
            .wtMenuTopDropIn()

            if entries.isEmpty {
                WTSectionCard {
                    Text(wtLang.tr("No packages could be loaded from the app bundle."))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                }
            } else {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            if index > 0 {
                                Divider()
                                    .padding(.leading, 14)
                            }
                            NavigationLink {
                                RepositoryDetailView(entry: entry)
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(entry.package.name ?? entry.fileName)
                                                .font(.subheadline.weight(.semibold))
                                                .fixedSize(horizontal: false, vertical: true)
                                            if installedBundleIDs.contains(entry.package.bundleID) {
                                                Text(wtLang.tr("Installed"))
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.green)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 2)
                                                    .background(Color.green.opacity(0.15), in: Capsule())
                                            }
                                        }
                                        Text(entry.package.bundleID)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                        Text(wtLang.tr("Files (%d)", entry.package.files.count) + " • " + wtFormatSize(entry.zipSize))
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer(minLength: 0)
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .simultaneousGesture(TapGesture().onEnded { _ in SoundEffects.playTap() })
                        }
                    }
                }
            }
        }
        // The "Installed" badge animates in instead of
        // snapping (v8.0 menu motion).
        .animation(.wtMenu, value: installedBundleIDs)
        .navigationTitle("Adnan.120hz Repository")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            entries = RepositoryStore.loadAll()
            installedBundleIDs = Set(DeployManager.loadHistory().map { $0.receipt.bundleID })
        }
    }
}

// MARK: - Detail (install via Deploy + save to Files)

struct RepositoryDetailView: View {
    @EnvironmentObject private var wtLang: WTLangStore
    let entry: RepositoryStore.Entry

    @StateObject private var deployManager = DeployManager()
    @State private var package: LoadedDeployPackage?
    @State private var resolveRequest = UUID()
    @State private var isInstalling = false
    @State private var installError: String?
    @State private var installDone = false
    /// Drives the automatic push to App Data once the
    /// package is registered in the store.
    @State private var navigateToAppData = false

    var body: some View {
        WTGlassPage {
            if let receipt = RepositoryStore.installedReceipt(for: entry) {
                WTSectionCard {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(wtLang.tr("Installed"))
                                .font(.subheadline.weight(.semibold))
                            Text(wtLang.tr("Installed on %@", RepositoryStore.displayDate(receipt)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }

            WTSectionCard {
                Button {
                    install()
                } label: {
                    if isInstalling {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(wtLang.tr("Installing…"))
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                    } else {
                        Label(wtLang.tr("Install"), systemImage: "square.and.arrow.down.on.square")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 11)
                            .contentShape(Rectangle())
                    }
                }
                .buttonStyle(.plain)
                .disabled(isInstalling)

                Divider()
                    .padding(.leading, 14)

                Button {
                    SoundEffects.playTap()
                    DeploySharePresenter.present(items: [entry.zipURL])
                } label: {
                    Label(wtLang.tr("Save to Files"), systemImage: "square.and.arrow.down")
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }

            if let installError {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(wtLang.tr("Something went wrong"), systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(installError)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }

            if installDone {
                WTSectionCard {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(wtLang.tr("Installed"))
                                    .font(.subheadline.weight(.semibold))
                                Text(wtLang.tr("Installed — find it under My Packages in App Data → Deploy Package."))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)

                        Divider()
                            .padding(.leading, 14)

                        Button {
                            SoundEffects.playTap()
                            navigateToAppData = true
                        } label: {
                            Label(wtLang.tr("Open App Data"), systemImage: "folder")
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 11)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            DeployPreviewSection(
                appDataManager: AppDataManager.shared,
                package: $package,
                deployManager: deployManager,
                resolveRequest: $resolveRequest
            )
        }
        .navigationTitle(entry.package.name ?? entry.fileName)
        .navigationBarTitleDisplayMode(.inline)
        .background(
            NavigationLink(destination: AppDataView(), isActive: $navigateToAppData) {
                EmptyView()
            }
        )
        .onAppear {
            if package == nil {
                package = entry.package
                resolveRequest = UUID()
            }
        }
    }

    private func install() {
        guard !isInstalling else { return }
        SoundEffects.playTap()
        isInstalling = true
        installError = nil
        let zipURL = entry.zipURL
        let bundleID = entry.package.bundleID
        Task {
            let result = await Task.detached(priority: .userInitiated) { () -> Result<StoredDeployPackage, DeployError> in
                if let existing = DeployManager.loadStoredPackages().first(where: { $0.bundleID == bundleID }) {
                    return .success(existing)
                }
                return DeployManager.importIntoStore(from: zipURL)
            }.value
            await MainActor.run {
                isInstalling = false
                switch result {
                case .success:
                    installDone = true
                    navigateToAppData = true
                case .failure(let error):
                    installError = error.message
                }
            }
        }
    }
}
