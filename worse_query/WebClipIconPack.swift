import Foundation
import UIKit
import SQLite3
import WorkTweaksBackupFFI

// MARK: - iOS 18 icon pack — WebClip engine (partial restore)
// GPL-3.0) — see ~/workspace/thermal-di-build-2/WEBCLIP-RESEARCH.md

// MARK: - WebClip payload

enum WebClipIconPack {

    /// Backup domain for every WebClip file.
    static let domain = "HomeDomain"

    /// Parent folder of every .webclip folder.
    static let webClipsPath = "Library/WebClips"

    static func folderName(for app: IconPackApp) -> String {
        let safeName = app.displayName
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "/", with: " ")
        return "Cowabunga_\(app.bundleID),\(safeName).webclip"
    }

    /// Relative path of the .webclip folder inside the domain.
    static func folderRelativePath(for app: IconPackApp) -> String {
        "\(webClipsPath)/\(folderName(for: app))"
    }

    /// Relative path of Info.plist inside the domain.
    static func infoPlistRelativePath(for app: IconPackApp) -> String {
        "\(folderRelativePath(for: app))/Info.plist"
    }

    /// Relative path of icon.png inside the domain.
    static func iconRelativePath(for app: IconPackApp) -> String {
        "\(folderRelativePath(for: app))/icon.png"
    }

    static func infoPlistData(for app: IconPackApp, hideDisplayNames: Bool, asAppClips: Bool) -> Data? {
        let dict: [String: Any] = [
            "ApplicationBundleIdentifier": app.bundleID,
            "ApplicationBundleVersion": 1,
            "ClassicMode": false,
            "ConfigurationIsManaged": false,
            "ContentMode": "UIWebClipContentModeRecommended",
            "FullScreen": true,
            "IconIsPrecomposed": false,
            "IconIsScreenShotBased": false,
            "IgnoreManifestScope": false,
            "IsAppClip": asAppClips,
            "Orientations": 0,
            "ScenelessBackgroundLaunch": false,
            "Title": hideDisplayNames ? "" : app.displayName,
            "WebClipStatusBarStyle": "UIWebClipStatusBarStyleDefault",
            "RemovalDisallowed": false,
        ]
        return try? PropertyListSerialization.data(fromPropertyList: dict, format: .xml, options: 0)
    }

    static func iconPNGData(for app: IconPackApp) -> Data? {
        guard let image = IconPackStyle.styledImage(for: app, style: IconPackStyle.current) else { return nil }
        return image.pngData()
    }
}

// MARK: - Multi-file minimal backup builder

enum WebClipBackupBuilder {

    enum BuildError: Error {
        case message(String)
    }

    /// One file to put in the backup: its relative path,
    /// its bytes, and its Manifest row ownership.
    struct BackupFile {
        let relativePath: String
        let data: Data
        let userID: FullBackupTemplateID
        let groupID: FullBackupTemplateID
    }

    static func filesForApps(_ apps: [IconPackApp], hideDisplayNames: Bool, asAppClips: Bool) -> Result<[BackupFile], BuildError> {
        var deduped: [IconPackApp] = []
        for app in apps {
            if let index = deduped.firstIndex(where: { $0.bundleID == app.bundleID }) {
                deduped[index] = app
            } else {
                deduped.append(app)
            }
        }
        var files: [BackupFile] = []
        for app in deduped {
            guard let plist = WebClipIconPack.infoPlistData(for: app, hideDisplayNames: hideDisplayNames, asAppClips: asAppClips) else {
                return .failure(.message("Could not build the WebClip Info.plist for \(app.displayName)."))
            }
            guard let icon = WebClipIconPack.iconPNGData(for: app) else {
                return .failure(.message("The iOS 18 icon for \(app.displayName) is missing from the app bundle (imageset \(app.imagesetName))."))
            }
            files.append(BackupFile(relativePath: WebClipIconPack.infoPlistRelativePath(for: app), data: plist, userID: .number(501), groupID: .string("mobile")))
            files.append(BackupFile(relativePath: WebClipIconPack.iconRelativePath(for: app), data: icon, userID: .number(501), groupID: .string("mobile")))
        }
        return .success(files)
    }

    static func build(apps: [IconPackApp], hideDisplayNames: Bool, asAppClips: Bool, udid: String) -> Result<URL, BuildError> {
        switch filesForApps(apps, hideDisplayNames: hideDisplayNames, asAppClips: asAppClips) {
        case .failure(let error): return .failure(error)
        case .success(let files): return build(files: files, udid: udid)
        }
    }

    /// Build the minimal backup for an already-resolved file
    /// list. Same Info/Manifest/Status plists as round-1.
    static func build(files: [BackupFile], udid: String) -> Result<URL, BuildError> {
        let dir = MinimalBackupBuilder.editedDir(udid: udid)
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: dir.path) {
                try fm.removeItem(at: dir)
            }
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            return .failure(.message("Could not create the partial-restore folder (\(error.localizedDescription))."))
        }
        let info: [String: Any] = [
            "DeviceName": UIDevice.current.name,
            "ProductType": machineName(),
            "ProductVersion": UIDevice.current.systemVersion,
            "TargetIdentifier": udid,
            "UniqueIdentifier": udid,
        ]
        let manifest: [String: Any] = [
            "IsEncrypted": false,
            "Version": "10.0",
            "WasPasscodeSet": false,
        ]
        let status: [String: Any] = [
            "SnapshotState": "finished",
            "IsFullBackup": false,
            "Version": "10.0",
            "UUID": udid,
        ]
        for (name, dict) in [("Info.plist", info), ("Manifest.plist", manifest), ("Status.plist", status)] {
            guard let data = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
                return .failure(.message("Could not encode \(name) for the partial-restore backup."))
            }
            do {
                try data.write(to: dir.appendingPathComponent(name), options: .atomic)
            } catch {
                return .failure(.message("Could not write \(name) (\(error.localizedDescription))."))
            }
        }
        // The blobs: raw file bytes at <xx>/<fileID>.
        for file in files {
            let fileID = FullBackupHash.fileID(domain: WebClipIconPack.domain, relativePath: file.relativePath)
            let blobURL = dir
                .appendingPathComponent(String(fileID.prefix(2)), isDirectory: true)
                .appendingPathComponent(fileID)
            do {
                try fm.createDirectory(at: blobURL.deletingLastPathComponent(), withIntermediateDirectories: true)
                try file.data.write(to: blobURL, options: .atomic)
            } catch {
                return .failure(.message("Could not write the blob for \(file.relativePath) (\(error.localizedDescription))."))
            }
        }
        // Manifest.db from scratch.
        switch writeManifestDB(dir: dir, files: files) {
        case .failure(let error): return .failure(error)
        case .success: break
        }
        return .success(dir)
    }

    private static func writeManifestDB(dir: URL, files: [BackupFile]) -> Result<Void, BuildError> {
        let dbPath = dir.appendingPathComponent("Manifest.db").path
        var handle: OpaquePointer?
        guard dbPath.withCString({ sqlite3_open_v2($0, &handle, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX, nil) }) == SQLITE_OK,
              let handle else {
            if let handle { FullBackupManifestDirectReader.closeSQLite(handle) }
            return .failure(.message("Manifest.db could not be created."))
        }
        defer { FullBackupManifestDirectReader.closeSQLite(handle) }
        sqlite3_busy_timeout(handle, 5000)
        func exec(_ sql: String) -> Bool {
            sql.withCString { sqlite3_exec(handle, $0, nil, nil, nil) == SQLITE_OK }
        }
        guard exec("CREATE TABLE Files ( fileID TEXT PRIMARY KEY, domain TEXT, relativePath TEXT, flags INTEGER, file BLOB)") else {
            return .failure(.message("Manifest.db: the Files table could not be created."))
        }
        guard exec("BEGIN") else {
            return .failure(.message("Manifest.db: the transaction could not start."))
        }
        let unixNow = Int(Date().timeIntervalSince1970)
        var inode: Int64 = 0
        var parentPaths: [String] = [""]
        for file in files {
            let components = file.relativePath.split(separator: "/").dropLast().map(String.init)
            var running = ""
            for component in components {
                running = running.isEmpty ? component : running + "/" + component
                if !parentPaths.contains(running) {
                    parentPaths.append(running)
                }
            }
        }
        // Directory rows use the first file's ownership
        // (all WebClip files are 501/"mobile").
        let dirUserID = files.first?.userID ?? .number(501)
        let dirGroupID = files.first?.groupID ?? .string("mobile")
        for parent in parentPaths {
            inode += 1
            let fileID = FullBackupHash.fileID(domain: WebClipIconPack.domain, relativePath: parent)
            let record: [String: Any] = [
                "Birth": NSNumber(value: unixNow),
                "Flags": NSNumber(value: 0),
                "GroupID": dirGroupID.plistValue,
                "InodeNumber": NSNumber(value: inode),
                "LastModified": NSNumber(value: unixNow),
                "LastStatusChange": NSNumber(value: unixNow),
                "Mode": NSNumber(value: 0o40755),
                "ProtectionClass": NSNumber(value: 4),
                "RelativePath": parent,
                "Size": NSNumber(value: 0),
                "UserID": dirUserID.plistValue,
            ]
            guard insertRow(handle: handle, fileID: fileID, domain: WebClipIconPack.domain, relativePath: parent, flags: 2, record: record) else {
                _ = exec("ROLLBACK")
                return .failure(.message("Manifest.db: the folder row for \(WebClipIconPack.domain)/\(parent) could not be written."))
            }
        }
        // The file rows.
        for file in files {
            inode += 1
            let fileID = FullBackupHash.fileID(domain: WebClipIconPack.domain, relativePath: file.relativePath)
            let record: [String: Any] = [
                "Birth": NSNumber(value: unixNow),
                "Flags": NSNumber(value: 0),
                "GroupID": file.groupID.plistValue,
                "InodeNumber": NSNumber(value: inode),
                "LastModified": NSNumber(value: unixNow),
                "LastStatusChange": NSNumber(value: unixNow),
                "Mode": NSNumber(value: 33188),
                "ProtectionClass": NSNumber(value: 4),
                "RelativePath": file.relativePath,
                "Size": NSNumber(value: file.data.count),
                "UserID": file.userID.plistValue,
            ]
            guard insertRow(handle: handle, fileID: fileID, domain: WebClipIconPack.domain, relativePath: file.relativePath, flags: 1, record: record) else {
                _ = exec("ROLLBACK")
                return .failure(.message("Manifest.db: the file row for \(WebClipIconPack.domain)/\(file.relativePath) could not be written."))
            }
        }
        guard exec("COMMIT") else {
            _ = exec("ROLLBACK")
            return .failure(.message("Manifest.db: the transaction could not commit — nothing was written."))
        }
        return .success(())
    }

    private static func insertRow(handle: OpaquePointer, fileID: String, domain: String, relativePath: String, flags: Int32, record: [String: Any]) -> Bool {
        guard let archive = FullBackupManifestWriter.archiveMBFile(record) else { return false }
        var insert: OpaquePointer?
        guard sqlite3_prepare_v2(handle, "INSERT INTO Files (fileID, domain, relativePath, flags, file) VALUES (?, ?, ?, ?, ?)", -1, &insert, nil) == SQLITE_OK,
              let insert else { return false }
        defer { sqlite3_finalize(insert) }
        sqlite3_bind_text(insert, 1, fileID, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        sqlite3_bind_text(insert, 2, domain, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        sqlite3_bind_text(insert, 3, relativePath, -1, unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        sqlite3_bind_int(insert, 4, flags)
        archive.withUnsafeBytes { ptr in
            sqlite3_bind_blob(insert, 5, ptr.baseAddress, Int32(archive.count), unsafeBitCast(-1, to: sqlite3_destructor_type.self))
        }
        return sqlite3_step(insert) == SQLITE_DONE
    }
}

// MARK: - WebClip partial restore runner

/// ported from WorkSlop; same restore flags as the
enum WebClipRestoreRunner {

    enum RunError: Error {
        case message(String)
    }

    /// Progress callback: bytes/files done, stage string.
    /// Mirrors FullBackupManager.handleRestoreProgress.
    nonisolated static func run(
        apps: [IconPackApp],
        hideDisplayNames: Bool,
        asAppClips: Bool,
        udid: String,
        progress: @escaping (UInt64, UInt64, UInt32, String) -> Void,
        log: @escaping (String) -> Void
    ) -> Result<String, RunError> {
        let transport = TransportGate.check()
        guard transport.isReady else {
            return .failure(.message("Pairing file and VPN tunnel are required before a restore. Go to Sandbox → Utilities → Get Pairing File and connect your VPN app."))
        }
        guard !apps.isEmpty else {
            return .failure(.message("Select at least one app to theme."))
        }
        let backupDir: URL
        switch WebClipBackupBuilder.build(apps: apps, hideDisplayNames: hideDisplayNames, asAppClips: asAppClips, udid: udid) {
        case .success(let dir): backupDir = dir
        case .failure(let error):
            switch error {
            case .message(let message): return .failure(.message(message))
            }
        }
        do {
            let entries = try FullBackupManifestReader.listFiles(backupDir: backupDir)
            for app in apps {
                for relativePath in [WebClipIconPack.infoPlistRelativePath(for: app), WebClipIconPack.iconRelativePath(for: app)] {
                    let fileID = FullBackupHash.fileID(domain: WebClipIconPack.domain, relativePath: relativePath)
                    guard entries.contains(where: { $0.fileID == fileID && $0.flags == 1 }) else {
                        return .failure(.message("The minimal backup has no file row for \(WebClipIconPack.domain)/\(relativePath) — refusing to restore."))
                    }
                }
            }
        } catch {
            return .failure(.message("The minimal backup's Manifest.db could not be read (\(error)) — refusing to restore."))
        }
        let keepAlive: KeepAlive = DispatchQueue.main.sync {
            MainActor.assumeIsolated {
                let keepAlive = KeepAlive()
                keepAlive.startAudio()
                return keepAlive
            }
        }
        var backgroundTask: UIBackgroundTaskIdentifier = .invalid
        backgroundTask = UIApplication.shared.beginBackgroundTask {
            UIApplication.shared.endBackgroundTask(backgroundTask)
            backgroundTask = .invalid
        }
        defer {
            DispatchQueue.main.sync {
                MainActor.assumeIsolated { keepAlive.stopAudio() }
            }
            if backgroundTask != .invalid {
                UIApplication.shared.endBackgroundTask(backgroundTask)
            }
        }
        let fileCount: Int = {
            (try? FullBackupManifestReader.listFiles(backupDir: backupDir).count) ?? (apps.count * 2)
        }()
        let transportProgress: @Sendable (Double, String) -> Void = { fraction, stage in
            let clamped = min(max(fraction, 0), 1)
            progress(
                UInt64(clamped * 100), 100,
                UInt32(Int(clamped * Double(max(fileCount, 1)))),
                stage
            )
        }
        let servedResult = WTTransportSync.pushPartialRestore(
            from: backupDir, udid: udid,
            progress: transportProgress, log: log)
        let served: Int
        switch servedResult {
        case .success(let count): served = count
        case .failure(let error):
            return .failure(.message(error.localizedDescription))
        }
        guard served > 0 else {
            return .failure(.message("The device confirmed the restore but requested no files — the icon pack was not applied."))
        }
        switch WTTransportSync.verifyRestore() {
        case .success(let confirmed):
            guard confirmed else {
                return .failure(.message("The device did not confirm the restore finished — it still reports restoring. Check the Log; the files may still be applying."))
            }
        case .failure(let error):
            log("Post-restore state check could not run (\(error.localizedDescription)) — proceeding on the in-exchange confirmation.")
        }
        log("Partial restore finished — device confirmed, \(served) file(s) served.")
        return .success("Restore finished — \(served) file(s) served to the device.")
    }
}
