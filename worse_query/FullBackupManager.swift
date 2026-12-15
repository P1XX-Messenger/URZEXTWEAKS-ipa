import Foundation
import Combine
import UIKit
import WorkTweaksBackupFFI

// MARK: - Full device backup manager (Phase 1 + Phase 2)

struct FullBackupSummary: Identifiable, Equatable {
    let udid: String
    let deviceName: String
    let productVersion: String
    /// Last Backup Date from Info.plist, or the FFI list's
    /// date when that parses.
    let date: Date?
    /// Total bytes of the backup directory on disk.
    let bytes: Int64
    /// Status.plist SnapshotState == "finished".
    let finished: Bool

    var id: String { udid }

    var backupDirName: String { udid }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

@MainActor
struct FullBackupError: Error {
    let message: String
}

final class FullBackupManager: ObservableObject {

    static let shared = FullBackupManager()

    // MARK: - Published state

    @Published var backups: [FullBackupSummary] = []
    @Published var isRefreshing = false
    @Published var isBackingUp = false
    @Published var progressBytesDone: UInt64 = 0
    @Published var progressBytesTotal: UInt64 = 0
    @Published var progressFilesDone: UInt32 = 0
    @Published var progressStage: String = ""
    @Published var backupStartedAt: Date? = nil
    @Published var lastProgressAt: Date? = nil
    @Published var statusMessage: String? = nil
    @Published var lastError: String? = nil
    @Published var startRefusal: String? = nil
    @Published var freeSpaceBytes: Int64? = nil
    @Published var isPreparingEditedCopy = false

    // MARK: - Restore state (Phase 3)

    @Published var isRestoring = false
    @Published var restoreBytesDone: UInt64 = 0
    @Published var restoreBytesTotal: UInt64 = 0
    @Published var restoreFilesDone: UInt32 = 0
    @Published var restoreStage: String = ""
    @Published var restoreStatusMessage: String? = nil
    @Published var restoreError: String? = nil

    private var cancelRequested = false

    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid

    /// True while a backup run holds the audio keep-alive.
    private let keepAlive = KeepAlive()

    // MARK: - Background task (stuck-backup fix, 2026-12-03)

    private func beginBackgroundTask() {
        guard backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask { [weak self] in
            Task { @MainActor in
                print("[FullBackup] background task expired — ending it; run continues under the audio keep-alive")
                self?.endBackgroundTask()
            }
        }
    }

    private func endBackgroundTask() {
        guard backgroundTask != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundTask)
        backgroundTask = .invalid
    }

    // MARK: - iOS-range gate (26.0 – 27.3 beta 1)

    var gateReason: String? {
        switch SupportInfo.normalDeployGate {
        case .available:
            return nil
        case .belowMinimum:
            return L("Requires iOS 26.0 or later.")
        case .aboveMaximum:
            return L("Blocked above iOS 27.3 beta 1 — worse_query is patched in iOS 27.3 beta 2.")
        case .unknownBuild:
            return L("Could not read this iPhone's iOS build number.")
        }
    }

    var isGateOpen: Bool { gateReason == nil }

    // MARK: - Transport gate

    var transportStatus: TransportGate.Status { TransportGate.check() }
    var isTransportReady: Bool { transportStatus.isReady }

    // MARK: - Paths

    /// Documents/FullBackups — pristine backups live here
    /// as <UDID>/, edited duplicates as <UDID>-edited/.
    var backupRoot: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return docs.appendingPathComponent("FullBackups", isDirectory: true)
    }

    func pristineDir(for udid: String) -> URL {
        backupRoot.appendingPathComponent(udid, isDirectory: true)
    }

    func editedDir(for udid: String) -> URL {
        backupRoot.appendingPathComponent("\(udid)-edited", isDirectory: true)
    }

    func hasEditedCopy(for udid: String) -> Bool {
        FileManager.default.fileExists(atPath: editedDir(for: udid).path)
    }

    // MARK: - Free-space pre-check

    static let minimumFreeSpaceBytes: Int64 = 5 * 1024 * 1024 * 1024

    func refreshFreeSpace() {
        let values = try? backupRoot.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        freeSpaceBytes = Int64(values?.volumeAvailableCapacityForImportantUsage ?? -1)
        if let free = freeSpaceBytes, free >= 0 {
            print("[FullBackup] free space on backup volume: \(free) bytes")
        }
    }

    /// Nil when there is room to start; a user-facing
    /// refusal otherwise.
    func freeSpaceRefusal() -> String? {
        refreshFreeSpace()
        guard let free = freeSpaceBytes, free >= 0 else { return nil }
        if free < Self.minimumFreeSpaceBytes {
            return L("Not enough free space on this iPhone to hold a full backup. Free some space and try again.")
        }
        return nil
    }

    // MARK: - Backup-encryption pre-check (FFI)

    nonisolated func checkWillEncrypt(pairingPath: String) -> Result<Bool, FullBackupError> {
        guard PairingStore.hasPairingFile else {
            return .failure(FullBackupError(message: "Pairing file is required before checking backup encryption."))
        }
        var outWillEncrypt: Int32 = 0
        var outError: UnsafeMutablePointer<CChar>? = nil
        let rc = pairingPath.withCString { pairC in
            al_backup_will_encrypt(pairC, &outWillEncrypt, &outError)
        }
        defer { if let p = outError { wtb_string_free(p) } }
        guard rc == 0 else {
            let err = outError.flatMap { String(validatingUTF8: $0) } ?? "rc=\(rc)"
            print("[FullBackup] will-encrypt check failed: \(err)")
            return .failure(FullBackupError(message: "Backup encryption could not be checked (\(err)) — the backup was not started."))
        }
        print("[FullBackup] WillEncrypt = \(outWillEncrypt != 0)")
        return .success(outWillEncrypt != 0)
    }

    // MARK: - List (FFI, with a local-scan fallback)

    func refreshBackups() {
        guard !isRefreshing else { return }
        isRefreshing = true
        let root = backupRoot.path
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            var outJSON: UnsafeMutablePointer<CChar>? = nil
            var outError: UnsafeMutablePointer<CChar>? = nil
            let rc = root.withCString { rootC in
                al_backup_list(rootC, &outJSON, &outError)
            }
            let jsonStr = outJSON.flatMap { String(validatingUTF8: $0) }
            let errStr = outError.flatMap { String(validatingUTF8: $0) }
            if let p = outJSON { wtb_string_free(p) }
            if let p = outError { wtb_string_free(p) }
            var found: [FullBackupSummary]? = nil
            if rc == 0, let jsonStr, let data = jsonStr.data(using: .utf8),
               let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] {
                found = array.compactMap { Self.summary(fromFFIListRow: $0) }
                print("[FullBackup] al_backup_list: \(found?.count ?? 0) backup(s)")
            } else {
                print("[FullBackup] al_backup_list failed (rc=\(rc)): \(errStr ?? "no detail") — falling back to a local scan")
            }
            let scanned = found ?? Self.scanBackupRoot()
            Task { @MainActor in
                guard let self else { return }
                self.backups = scanned.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
                self.isRefreshing = false
            }
        }
    }

    private nonisolated static func summary(fromFFIListRow row: [String: Any]) -> FullBackupSummary? {
        guard let udid = row["udid"] as? String, !udid.isEmpty else { return nil }
        var date: Date? = nil
        if let dateStr = row["date"] as? String {
            date = ISO8601DateFormatter().date(from: dateStr)
                ?? {
                    let f = DateFormatter()
                    f.locale = Locale(identifier: "en_US_POSIX")
                    f.dateFormat = "yyyy-MM-dd HH:mm:ss Z"
                    return f.date(from: dateStr)
                }()
        }
        return FullBackupSummary(
            udid: udid,
            deviceName: row["device_name"] as? String ?? udid,
            productVersion: row["product_version"] as? String ?? "",
            date: date,
            bytes: (row["bytes"] as? NSNumber)?.int64Value ?? 0,
            finished: row["finished"] as? Bool ?? false
        )
    }

    nonisolated static func scanBackupRoot() -> [FullBackupSummary] {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let root = docs.appendingPathComponent("FullBackups", isDirectory: true)
        guard let children = try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
            return []
        }
        var out: [FullBackupSummary] = []
        for dir in children where dir.lastPathComponent.hasSuffix("-edited") == false {
            var isDir: ObjCBool = false
            guard FileManager.default.fileExists(atPath: dir.path, isDirectory: &isDir), isDir.boolValue,
                  FileManager.default.fileExists(atPath: dir.appendingPathComponent("Info.plist").path)
                    || FileManager.default.fileExists(atPath: dir.appendingPathComponent("Manifest.db").path)
                    || FileManager.default.fileExists(atPath: dir.appendingPathComponent("Status.plist").path) else {
                continue
            }
            let udid = dir.lastPathComponent
            let info = plistDictionary(at: dir.appendingPathComponent("Info.plist"))
            let status = plistDictionary(at: dir.appendingPathComponent("Status.plist"))
            let manifest = plistDictionary(at: dir.appendingPathComponent("Manifest.plist"))
            let isEncrypted = (manifest?["IsEncrypted"] as? NSNumber)?.boolValue ?? false
            if isEncrypted {
                print("[FullBackup] scan: skipping encrypted backup \(udid)")
                continue
            }
            let finished = (status?["SnapshotState"] as? String) == "finished"
            let bytes = directorySize(dir)
            out.append(FullBackupSummary(
                udid: udid,
                deviceName: info?["DeviceName"] as? String ?? udid,
                productVersion: info?["ProductVersion"] as? String ?? "",
                date: info?["Last Backup Date"] as? Date,
                bytes: bytes,
                finished: finished
            ))
        }
        print("[FullBackup] local scan: \(out.count) backup(s) under FullBackups/")
        return out
    }

    private nonisolated static func plistDictionary(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = plist as? [String: Any] else { return nil }
        return dict
    }

    private nonisolated static func directorySize(_ url: URL) -> Int64 {
        var total: Int64 = 0
        guard let enumerator = FileManager.default.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        for case let file as URL in enumerator {
            if let size = try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    func finishedBackupDir(fromJSON jsonStr: String?) -> URL? {
        guard let jsonStr, let data = jsonStr.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let dir = obj["backup_dir"] as? String, !dir.isEmpty {
            return URL(fileURLWithPath: dir, isDirectory: true)
        }
        if let udid = obj["udid"] as? String, !udid.isEmpty {
            return pristineDir(for: udid)
        }
        return nil
    }

    // MARK: - Backup start / cancel

    func startBackup() {
        guard !isBackingUp else { return }
        lastError = nil
        startRefusal = nil
        statusMessage = nil
        if let reason = gateReason {
            startRefusal = reason
            print("[FullBackup] start refused (iOS gate): \(reason)")
            return
        }
        guard isTransportReady else {
            startRefusal = "Pairing file and VPN tunnel are required before a full backup. Go to Sandbox → Utilities → Get Pairing File and connect your VPN app."
            print("[FullBackup] start refused (transport not ready)")
            return
        }
        if let refusal = freeSpaceRefusal() {
            startRefusal = refusal
            print("[FullBackup] start refused (free space)")
            return
        }

        isBackingUp = true
        cancelRequested = false
        progressBytesDone = 0
        progressBytesTotal = 0
        progressFilesDone = 0
        progressStage = ""
        backupStartedAt = Date()
        lastProgressAt = Date()
        keepAlive.startAudio()
        beginBackgroundTask()
        print("[FullBackup] starting full backup into \(backupRoot.path)")

        let pairingPath = PairingController.pairingFilePath()
        let root = backupRoot.path
        // Point the backup Rust core at the VPN gateway (10.7.0.1),
        // the same target every other Airlift feature uses.
        "10.7.0.1".withCString { _ = wtb_set_target_host($0) }

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            // Encryption pre-check first, off the main
            // thread — it opens a lockdown session.
            switch self.checkWillEncrypt(pairingPath: pairingPath) {
            case .failure(let message):
                Task { @MainActor in self.failStart(message.message) }
                return
            case .success(true):
                Task { @MainActor in
                    self.failStart(L("Backup encryption is on — turn off backup encryption in Finder or iTunes first (you need the backup password), then try again."))
                }
                print("[FullBackup] start refused (backup encryption on)")
                return
            case .success(false):
                break
            }

            var outJSON: UnsafeMutablePointer<CChar>? = nil
            var outError: UnsafeMutablePointer<CChar>? = nil
            let rc = pairingPath.withCString { pairC in
                root.withCString { rootC in
                    al_backup_start(
                        pairC, rootC,
                        { _, msg in
                            guard let msg else { return }
                            FullBackupManager.handleLogLine(String(cString: msg))
                        },
                        nil,
                        { _, bytesDone, bytesTotal, filesDone, stage in
                            FullBackupManager.handleProgress(
                                bytesDone: bytesDone,
                                bytesTotal: bytesTotal,
                                filesDone: filesDone,
                                stage: stage.flatMap { String(validatingUTF8: $0) } ?? ""
                            )
                        },
                        nil,
                        &outJSON, &outError
                    )
                }
            }
            let jsonStr = outJSON.flatMap { String(validatingUTF8: $0) }
            let errStr = outError.flatMap { String(validatingUTF8: $0) }
            if let p = outJSON { wtb_string_free(p) }
            if let p = outError { wtb_string_free(p) }
            Task { @MainActor in
                // `self` is already the non-optional value unwrapped by
                // the outer `[weak self]` guard above; no second unwrap.
                self.keepAlive.stopAudio()
                self.endBackgroundTask()
                self.isBackingUp = false
                if self.cancelRequested {
                    self.statusMessage = L("Backup cancelled.")
                    print("[FullBackup] cancelled by user")
                } else if rc == 0 {
                    self.statusMessage = L("Full backup finished.")
                    print("[FullBackup] finished: \(jsonStr ?? "")")
                    if let dir = self.finishedBackupDir(fromJSON: jsonStr) {
                        switch FullBackupManifestReader.validateManifest(backupDir: dir) {
                        case .success:
                            break
                        case .failure(let reason):
                            self.lastError = reason.message
                            print("[FullBackup] finished but Manifest.db failed validation: \(reason.message)")
                        }
                    }
                    self.refreshBackups()
                } else {
                    if let errStr, errStr.contains("backup interrupted: timed out") {
                        self.lastError = L("The backup was interrupted — the iPhone stopped sending data for 10 minutes. It may be locked or waiting for the passcode. Keep the iPhone unlocked and try again.")
                    } else if let errStr, errStr.contains("error 105") {
                        self.lastError = L("Not enough free space on this iPhone for the full backup. A full backup needs about as much free space as the data on the iPhone. Free some space and try again.")
                    } else {
                        self.lastError = "\(L("Full backup failed.")) \(errStr ?? "rc=\(rc)")"
                    }
                    print("[FullBackup] failed (rc=\(rc)): \(errStr ?? "")")
                }
            }
        }
    }

    private func failStart(_ message: String) {
        keepAlive.stopAudio()
        endBackgroundTask()
        isBackingUp = false
        startRefusal = message
        print("[FullBackup] start refused: \(message)")
    }

    func cancelBackup() {
        guard isBackingUp else { return }
        cancelRequested = true
        al_backup_cancel()
        print("[FullBackup] cancel requested")
    }

    func deleteBackup(udid: String) {
        let pristine = pristineDir(for: udid)
        let edited = editedDir(for: udid)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            try? FileManager.default.removeItem(at: pristine)
            try? FileManager.default.removeItem(at: edited)
            print("[FullBackup] deleted backup \(udid) (pristine + edited copy if present)")
            Task { @MainActor in
                self?.refreshBackups()
            }
        }
    }

    // MARK: - Restore start (Phase 3)

    func startRestore(backup: FullBackupSummary) {
        guard !isRestoring else { return }
        restoreError = nil
        restoreStatusMessage = nil
        if let reason = gateReason {
            restoreError = reason
            print("[FullBackup] restore refused (iOS gate): \(reason)")
            return
        }
        guard isTransportReady else {
            restoreError = "Pairing file and VPN tunnel are required before a restore. Go to Sandbox → Utilities → Get Pairing File and connect your VPN app."
            print("[FullBackup] restore refused (transport not ready)")
            return
        }
        guard hasSavedModifications(udid: backup.udid) else {
            restoreError = "This backup has no saved changes — restore runs only on the modified backup."
            print("[FullBackup] restore refused (no saved modifications for \(backup.udid))")
            return
        }

        isRestoring = true
        restoreBytesDone = 0
        restoreBytesTotal = 0
        restoreFilesDone = 0
        restoreStage = ""
        keepAlive.startAudio()
        beginBackgroundTask()
        print("[FullBackup] starting restore of the edited backup for \(backup.udid)")

        let edited = editedDir(for: backup.udid)
        let udid = backup.udid
        let pairingPath = PairingController.pairingFilePath()

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            let result = FullBackupRestore.restore(backupDir: edited, udid: udid, pairingPath: pairingPath)
            Task { @MainActor in
                // `self` is already the non-optional value unwrapped by
                // the outer `[weak self]` guard above; no second unwrap.
                self.keepAlive.stopAudio()
                self.endBackgroundTask()
                self.isRestoring = false
                switch result {
                case .success(let message):
                    self.restoreStatusMessage = L("Restore finished. Restart the iPhone manually now.")
                    print("[FullBackup] restore finished: \(message)")
                case .failure(let error):
                    let detail: String
                    switch error {
                    case .preCheckFailed(let message), .restoreFailed(let message):
                        detail = message
                    }
                    if detail.contains("restore interrupted: timed out") {
                        self.restoreError = L("The restore was interrupted — the iPhone stopped sending data for 10 minutes. It may be locked or waiting for the passcode. Keep the iPhone unlocked and try again.")
                    } else {
                        self.restoreError = detail
                    }
                    print("[FullBackup] restore failed: \(detail)")
                }
            }
        }
    }

    // MARK: - Modified-backup detection (Phase 3)

    func hasSavedModifications(udid: String) -> Bool {
        !modifiedFiles(udid: udid).isEmpty
    }

    func modifiedFiles(udid: String) -> [FullBackupModifiedFile] {
        FullBackupModifiedFiles.modifiedFiles(pristineDir: pristineDir(for: udid), editedDir: editedDir(for: udid))
    }

    // MARK: - C-callback trampolines (nonisolated)

    nonisolated static func handleLogLine(_ line: String) {
        // The print IS the Log. The status line is left
        // alone — log lines arrive far too often to show.
        print("[FullBackup] \(line)")
    }

    nonisolated static func handleProgress(bytesDone: UInt64, bytesTotal: UInt64, filesDone: UInt32, stage: String) {
        Task { @MainActor in
            if bytesDone != shared.progressBytesDone
                || bytesTotal != shared.progressBytesTotal
                || filesDone != shared.progressFilesDone {
                shared.lastProgressAt = Date()
            }
            shared.progressBytesDone = bytesDone
            shared.progressBytesTotal = bytesTotal
            shared.progressFilesDone = filesDone
            shared.progressStage = stage
        }
    }

    nonisolated static func handleRestoreProgress(bytesDone: UInt64, bytesTotal: UInt64, filesDone: UInt32, stage: String) {
        Task { @MainActor in
            shared.restoreBytesDone = bytesDone
            shared.restoreBytesTotal = bytesTotal
            shared.restoreFilesDone = filesDone
            shared.restoreStage = stage
        }
    }

    // MARK: - Copy-on-write edited duplicate (Phase 2)

    func prepareEditedCopy(for udid: String, completion: @escaping (Result<URL, FullBackupError>) -> Void) {
        let edited = editedDir(for: udid)
        if FileManager.default.fileExists(atPath: edited.path) {
            print("[FullBackup] edited copy already exists: \(edited.path)")
            completion(.success(edited))
            return
        }
        let pristine = pristineDir(for: udid)
        guard FileManager.default.fileExists(atPath: pristine.path) else {
            completion(.failure(FullBackupError(message: "The pristine backup for \(udid) is missing.")))
            return
        }
        isPreparingEditedCopy = true
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            do {
                try FileManager.default.copyItem(at: pristine, to: edited)
                print("[FullBackup] edited copy created: \(edited.path) (pristine untouched at \(pristine.path))")
                Task { @MainActor in
                    self?.isPreparingEditedCopy = false
                    completion(.success(edited))
                }
            } catch {
                print("[FullBackup] edited copy failed: \(error)")
                Task { @MainActor in
                    self?.isPreparingEditedCopy = false
                    completion(.failure(FullBackupError(message: "The edited copy could not be created (\(error.localizedDescription)). Nothing was changed.")))
                }
            }
        }
    }

    /// Whether the blob in the edited copy differs from the
    /// pristine blob — i.e. this file has a staged edit.
    func isFileStaged(udid: String, fileID: String) -> Bool {
        let pristine = FullBackupManifestReader.blobURL(backupDir: pristineDir(for: udid), fileID: fileID)
        let edited = FullBackupManifestReader.blobURL(backupDir: editedDir(for: udid), fileID: fileID)
        guard let a = try? Data(contentsOf: pristine),
              let b = try? Data(contentsOf: edited) else { return false }
        return a != b
    }
}
