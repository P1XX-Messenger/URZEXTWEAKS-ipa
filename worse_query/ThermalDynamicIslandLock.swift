import Foundation
import Combine

// MARK: - Disable Thermal / Disable Dynamic Island lock / backup flow

enum ThermalDILock {

    /// This iPhone's iOS major version.
    static var iosMajor: Int {
        ProcessInfo.processInfo.operatingSystemVersion.majorVersion
    }

    /// True on iOS 27 — photo/video backup is required.
    static var requiresPhotoBackup: Bool { iosMajor >= 27 }

    /// True on iOS 26 and 27 — thermal backup is required.
    static var requiresThermalBackup: Bool { iosMajor >= 26 }

    static var savedPhotoVideoCount: Int {
        PhotoBackupStore.backedUpFiles().filter { PhotoBackupStore.isImageOrVideo($0) }.count
    }

    static var photosDone: Bool { savedPhotoVideoCount >= 1 }

    static var thermalBackupDone: Bool { ThermalBackupStore.hasBackup }

    /// True when the menu (Disable Thermal or Disable
    /// Dynamic Island) may be used.
    static var isUnlocked: Bool {
        (!requiresPhotoBackup || photosDone) &&
        (!requiresThermalBackup || thermalBackupDone)
    }

    enum BoxState {
        case locked
        case pending
        case done

        /// The label key for the box's state row.
        var labelKey: String {
            switch self {
            case .locked: return "Locked"
            case .pending: return "Pending"
            case .done: return "Backup done"
            }
        }
    }

    static var photoBoxState: BoxState {
        if photosDone { return .done }
        return requiresPhotoBackup ? .locked : .pending
    }

    static var thermalBoxState: BoxState {
        if thermalBackupDone { return .done }
        return requiresThermalBackup ? .locked : .pending
    }
}

final class ThermalDILockStore: ObservableObject {
    @Published private(set) var photoCount: Int = 0
    @Published private(set) var thermalDone: Bool = false
    @Published private(set) var unlocked: Bool = false

    func refresh() {
        photoCount = ThermalDILock.savedPhotoVideoCount
        thermalDone = ThermalDILock.thermalBackupDone
        unlocked = ThermalDILock.isUnlocked
    }
}

// MARK: - Thermal backup
enum CaptureRead {
    case found(Data)
    case absent
    case failed
}

enum ThermalBackupStore {

    enum Source: String {
        case escape = "escape"
        case fullBackup = "fullBackup"
        case unknown = "unknown"
        case absent = "absent"
        /// The file as the engine last wrote it (Apply succeeded) —
        /// the merge base for the next Apply of the inverse feature.
        case applied = "applied"
    }

    struct Metadata: Codable {
        let savedAt: String
        let source: String
        let thermalKeyPresent: Bool?
    }

    static var folderURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("ThermalBackup", isDirectory: true)
    }

    static var plistURL: URL { folderURL.appendingPathComponent("disabled.plist") }
    static var metadataURL: URL { folderURL.appendingPathComponent("ThermalBackup.json") }

    static var hasBackup: Bool {
        FileManager.default.fileExists(atPath: metadataURL.path)
    }

    /// The saved plist bytes, if capture found the file.
    static func savedPlist() -> Data? {
        try? Data(contentsOf: plistURL)
    }

    static func metadata() -> Metadata? {
        guard let data = try? Data(contentsOf: metadataURL),
              let meta = try? JSONDecoder().decode(Metadata.self, from: data) else { return nil }
        return meta
    }

    static func capture(completion: @escaping (Result<Metadata, MessageError>) -> Void) {
        let backups = FullBackupManager.shared.backups
        DispatchQueue.global(qos: .userInitiated).async {
            let result = captureSync(backups: backups)
            DispatchQueue.main.async { completion(result) }
        }
    }

    private static func captureSync(backups: [FullBackupSummary]) -> Result<Metadata, MessageError> {
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
        } catch {
            return .failure(MessageError(message: "Could not create the ThermalBackup folder (\(error.localizedDescription))."))
        }
        // 1. Live file via the sandbox escape.
        let live = readLiveDisabledPlist()
        print("[ThermalBackup] live read: \(live)")
        switch live {
        case .found(let live):
            return save(plist: live, source: .escape)
        case .absent:
            // The grant ran and the file is not there — that is
            // proof of absence, not a failure to read.
            return recordAbsent()
        case .failed:
            break
        }
        // 2. Newest local full backup.
        let fromBackup = readFromNewestFullBackup(backups: backups)
        print("[ThermalBackup] full-backup read: \(fromBackup)")
        switch fromBackup {
        case .found(let fromBackup):
            return save(plist: fromBackup, source: .fullBackup)
        case .absent:
            // The backup enumerates every file; no row for this
            // path means it does not exist on the device.
            return recordAbsent()
        case .failed:
            break
        }
        print("[ThermalBackup] state unreadable — recording unknown")
        let meta = Metadata(
            savedAt: ISO8601DateFormatter().string(from: Date()),
            source: Source.unknown.rawValue,
            thermalKeyPresent: nil
        )
        do {
            let data = try JSONEncoder().encode(meta)
            try data.write(to: metadataURL, options: .atomic)
            try? fm.removeItem(at: plistURL)
        } catch {
            return .failure(MessageError(message: "Could not record the thermal backup (\(error.localizedDescription))."))
        }
        return .success(meta)
    }

    static func recordAbsent() -> Result<Metadata, MessageError> {
        let meta = Metadata(
            savedAt: ISO8601DateFormatter().string(from: Date()),
            source: Source.absent.rawValue,
            thermalKeyPresent: false
        )
        do {
            let data = try JSONEncoder().encode(meta)
            try data.write(to: metadataURL, options: .atomic)
            try? FileManager.default.removeItem(at: plistURL)
        } catch {
            return .failure(MessageError(message: "Could not record the thermal backup (\(error.localizedDescription))."))
        }
        return .success(meta)
    }

    static func recordApplied(_ plist: Data) -> Result<Metadata, MessageError> {
        save(plist: plist, source: .applied)
    }

    private static func save(plist: Data, source: Source) -> Result<Metadata, MessageError> {
        let keyPresent: Bool? = {
            guard let dict = try? PropertyListSerialization.propertyList(from: plist, options: [], format: nil) as? [String: Any] else { return nil }
            return dict["com.apple.thermalmonitord"] != nil
        }()
        let meta = Metadata(
            savedAt: ISO8601DateFormatter().string(from: Date()),
            source: source.rawValue,
            thermalKeyPresent: keyPresent
        )
        do {
            try plist.write(to: plistURL, options: .atomic)
            let data = try JSONEncoder().encode(meta)
            try data.write(to: metadataURL, options: .atomic)
        } catch {
            return .failure(MessageError(message: "Could not save the thermal backup (\(error.localizedDescription))."))
        }
        return .success(meta)
    }

    private static func readLiveDisabledPlist() -> CaptureRead {
        // Canonical spelling: /var is a symlink to
        // /private/var (see canonicalScanPath).
        let path = "/private/var/db/com.apple.xpc.launchd/disabled.plist"
        let handle = consumeExtension(path, create: false)
        guard handle > 0 else { return .failed }
        defer { releaseExtension(handle) }
        guard FileManager.default.fileExists(atPath: path) else { return .absent }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return .failed }
        return .found(data)
    }

    private static func readFromNewestFullBackup(backups: [FullBackupSummary]) -> CaptureRead {
        guard let newest = backups.first else { return .failed }
        let dir = FullBackupManager.shared.pristineDir(for: newest.udid)
        guard let entries = try? FullBackupManifestReader.listFiles(backupDir: dir) else { return .failed }
        guard let entry = entries.first(where: {
                  $0.domain == "DatabaseDomain" &&
                  $0.relativePath == "com.apple.xpc.launchd/disabled.plist" &&
                  $0.flags == 1
              }) else { return .absent }
        let blobURL = FullBackupManifestReader.blobURL(backupDir: dir, fileID: entry.fileID)
        guard let data = try? Data(contentsOf: blobURL) else { return .failed }
        return .found(data)
    }

    /// Zips the saved thermal backup (metadata + plist) so it can be kept
    /// as a file after a revoke or reinstall (v10.0).
    static func exportZip() -> URL? {
        guard hasBackup else { return nil }
        let fm = FileManager.default
        let out = fm.temporaryDirectory.appendingPathComponent("ThermalBackup.zip")
        try? fm.removeItem(at: out)
        let writer = WTStoredZipWriter(url: out)
        guard writer.open() else { return nil }
        var ok = true
        if fm.fileExists(atPath: metadataURL.path),
           !writer.addFile(name: "ThermalBackup.json", path: metadataURL.path) {
            ok = false
        }
        if fm.fileExists(atPath: plistURL.path),
           !writer.addFile(name: "disabled.plist", path: plistURL.path) {
            ok = false
        }
        writer.close(success: ok)
        guard ok else {
            try? fm.removeItem(at: out)
            return nil
        }
        return out
    }

    /// Restores a thermal backup exported earlier (after a revoke or
    /// reinstall), so Enable Thermal can work again (v10.0).
    static func importZip(from url: URL) -> Result<Metadata, MessageError> {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else {
            return .failure(MessageError(message: "Could not read this file."))
        }
        let entries: [String: Data]
        switch DeployManager.zipEntries(from: data) {
        case .success(let dict):
            entries = dict
        case .failure(let error):
            return .failure(MessageError(message: error.message))
        }
        func entry(_ leaf: String) -> Data? {
            if let direct = entries[leaf] { return direct }
            return entries.first { $0.key.hasSuffix("/" + leaf) }?.value
        }
        guard let metaData = entry("ThermalBackup.json"),
              let meta = try? JSONDecoder().decode(Metadata.self, from: metaData) else {
            return .failure(MessageError(message: "That file is not a Thermal backup — ThermalBackup.json is missing from it."))
        }
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: folderURL, withIntermediateDirectories: true)
            try metaData.write(to: metadataURL, options: .atomic)
            if let plist = entry("disabled.plist") {
                try plist.write(to: plistURL, options: .atomic)
            } else {
                try? fm.removeItem(at: plistURL)
            }
        } catch {
            return .failure(MessageError(message: "Could not restore the thermal backup (\(error.localizedDescription))."))
        }
        return .success(meta)
    }
}
