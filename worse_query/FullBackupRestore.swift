import Foundation
import WorkTweaksBackupFFI

// MARK: - Full backup restore (Phase 3)

enum FullBackupRestore {

    enum RestoreError: Error {
        case preCheckFailed(String)
        case restoreFailed(String)
    }

    static func restore(
        backupDir: URL,
        udid: String,
        pairingPath: String
    ) -> Result<String, RestoreError> {
        switch preRestoreChecks(backupDir: backupDir, udid: udid) {
        case .failure(let error):
            return .failure(error)
        case .success:
            break
        }
        // Point the backup Rust core at the VPN gateway (10.7.0.1),
        // the same target every other Airlift feature uses.
        "10.7.0.1".withCString { _ = wtb_set_target_host($0) }
        let options = restoreOptionsJSON()
        let root = backupDir.deletingLastPathComponent().path
        var outJSON: UnsafeMutablePointer<CChar>? = nil
        var outError: UnsafeMutablePointer<CChar>? = nil
        let rc = pairingPath.withCString { pairC in
            root.withCString { rootC in
                options.withCString { optsC in
                    al_restore_start(
                        pairC, rootC, optsC,
                        { _, msg in
                            guard let msg else { return }
                            FullBackupManager.handleLogLine(String(cString: msg))
                        },
                        nil,
                        { _, bytesDone, bytesTotal, filesDone, stage in
                            FullBackupManager.handleRestoreProgress(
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
        }
        let jsonStr = outJSON.flatMap { String(validatingUTF8: $0) }
        let errStr = outError.flatMap { String(validatingUTF8: $0) }
        if let p = outJSON { wtb_string_free(p) }
        if let p = outError { wtb_string_free(p) }
        guard rc == 0 else {
            return .failure(.restoreFailed(errStr ?? "restore failed (rc=\(rc))"))
        }
        return .success(jsonStr ?? "Restore finished.")
    }

    // MARK: - Pre-restore checks

    /// All pre-restore checks, in order.
    static func preRestoreChecks(backupDir: URL, udid: String) -> Result<Void, RestoreError> {
        if case .failure(let error) = checkStatusFinished(backupDir: backupDir) { return .failure(error) }
        if case .failure(let error) = checkInfoPresent(backupDir: backupDir) { return .failure(error) }
        if case .failure(let error) = checkNotEncrypted(backupDir: backupDir) { return .failure(error) }
        if case .failure(let error) = checkManifestReadable(backupDir: backupDir) { return .failure(error) }
        if case .failure(let error) = checkManifestDeviceShaped(backupDir: backupDir) { return .failure(error) }
        if case .failure(let error) = checkBackupDirMatchesUDID(backupDir: backupDir, udid: udid) { return .failure(error) }
        if case .failure(let error) = checkIsModified(backupDir: backupDir, udid: udid) { return .failure(error) }
        return .success(())
    }

    /// Status.plist SnapshotState must be "finished" — an
    /// unfinished backup must never be restored.
    static func checkStatusFinished(backupDir: URL) -> Result<Void, RestoreError> {
        guard let status = plistDictionary(at: backupDir.appendingPathComponent("Status.plist")),
              (status["SnapshotState"] as? String) == "finished" else {
            return .failure(.preCheckFailed("Status.plist does not say this backup finished — refusing to restore an unfinished backup."))
        }
        return .success(())
    }

    /// Info.plist must be present — idevicebackup2 refuses
    /// to restore a backup without one.
    static func checkInfoPresent(backupDir: URL) -> Result<Void, RestoreError> {
        let infoURL = backupDir.appendingPathComponent("Info.plist")
        guard FileManager.default.fileExists(atPath: infoURL.path),
              plistDictionary(at: infoURL) != nil else {
            return .failure(.preCheckFailed("Info.plist is missing or unreadable — refusing to restore."))
        }
        return .success(())
    }

    /// Manifest.plist IsEncrypted must be false — encrypted
    /// backups are out of scope for this feature.
    static func checkNotEncrypted(backupDir: URL) -> Result<Void, RestoreError> {
        guard let manifest = plistDictionary(at: backupDir.appendingPathComponent("Manifest.plist")) else {
            return .failure(.preCheckFailed("Manifest.plist is missing or unreadable — refusing to restore."))
        }
        if (manifest["IsEncrypted"] as? NSNumber)?.boolValue == true {
            return .failure(.preCheckFailed("This backup is encrypted — encrypted restores are not supported."))
        }
        return .success(())
    }

    static func checkManifestReadable(backupDir: URL) -> Result<Void, RestoreError> {
        do {
            let files = try FullBackupManifestReader.listFiles(backupDir: backupDir)
            guard !files.isEmpty else {
                return .failure(.preCheckFailed("Manifest.db lists no files — refusing to restore an empty manifest."))
            }
        } catch {
            return .failure(.preCheckFailed("Manifest.db could not be read (\(error)) — refusing to restore."))
        }
        return .success(())
    }

    static func checkManifestDeviceShaped(backupDir: URL) -> Result<Void, RestoreError> {
        var badFileID: String? = nil
        var badReason: String? = nil
        var checked = 0
        do {
            try FullBackupManifestDirectReader.enumerateFileBlobs(backupDir: backupDir) { fileID, blob in
                checked += 1
                guard badFileID == nil else { return }
                if let reason = FullBackupManifestReader.validateFileBlobStrict(blob) {
                    badFileID = fileID
                    badReason = reason
                }
            }
        } catch {
            return .failure(.preCheckFailed("Manifest.db could not be read (\(error)) — refusing to restore."))
        }
        if let badFileID, let badReason {
            return .failure(.preCheckFailed("The manifest row \(badFileID) is not in the device's format (\(badReason)) — refusing to restore. Open Browse Backup and tap Repair Manifest first."))
        }
        print("[FullBackup] pre-restore: \(checked) manifest row(s) in device format")
        return .success(())
    }

    static func checkBackupDirMatchesUDID(backupDir: URL, udid: String) -> Result<Void, RestoreError> {
        guard backupDir.lastPathComponent == "\(udid)-edited" else {
            return .failure(.preCheckFailed("Backup directory \(backupDir.lastPathComponent) is not the edited backup \(udid)-edited — restore runs only on the modified backup, never on a raw backup."))
        }
        return .success(())
    }

    static func checkIsModified(backupDir: URL, udid: String) -> Result<Void, RestoreError> {
        guard backupDir.lastPathComponent == "\(udid)-edited" else {
            return .failure(.preCheckFailed("This is not the edited backup — restore runs only on the modified backup (\(udid)-edited), never on a raw backup."))
        }
        let pristineDir = backupDir.deletingLastPathComponent().appendingPathComponent(udid, isDirectory: true)
        switch FullBackupModifiedFiles.modifiedFilesResult(pristineDir: pristineDir, editedDir: backupDir) {
        case .failure(let error):
            return .failure(.preCheckFailed("The edited backup could not be compared against the pristine backup (\(error.message)) — refusing to restore."))
        case .success(let modified):
            guard !modified.isEmpty else {
                return .failure(.preCheckFailed("This edited backup has no saved changes yet — restore runs only on a backup with saved modifications."))
            }
            if case .failure(let error) = checkModifiedBlobsPresent(backupDir: backupDir, modified: modified) {
                return .failure(error)
            }
            print("[FullBackup] pre-restore: \(modified.count) modified file(s) in the edited backup")
            return .success(())
        }
    }

    static func checkModifiedBlobsPresent(backupDir: URL, modified: [FullBackupModifiedFile]) -> Result<Void, RestoreError> {
        let entries: [FullBackupFileEntry]
        do {
            entries = try FullBackupManifestReader.listFiles(backupDir: backupDir)
        } catch {
            return .failure(.preCheckFailed("Manifest.db could not be read (\(error)) — refusing to restore."))
        }
        var flagsByID: [String: Int] = [:]
        for entry in entries { flagsByID[entry.fileID] = entry.flags }
        for file in modified {
            guard flagsByID[file.fileID] == 1 else { continue }
            let blobURL = FullBackupManifestReader.blobURL(backupDir: backupDir, fileID: file.fileID)
            guard FileManager.default.fileExists(atPath: blobURL.path) else {
                return .failure(.preCheckFailed("The edited file \(file.domain)/\(file.relativePath) has no blob in the edited backup — refusing to restore."))
            }
        }
        return .success(())
    }

    // MARK: - Restore options

    static func restoreOptionsJSON() -> String {
        let options: [String: Any] = [
            "RestoreSystemFiles": true,
            "RestoreShouldReboot": false,
            "RestoreDontCopyBackup": true,
            "RestorePreserveSettings": true,
            "RemoveItemsNotRestored": false,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: options),
              let json = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return json
    }

    private static func plistDictionary(at url: URL) -> [String: Any]? {
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil),
              let dict = plist as? [String: Any] else { return nil }
        return dict
    }
}
