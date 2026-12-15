import Foundation
import UIKit
import SQLite3
import CryptoKit
import WorkTweaksBackupFFI

// MARK: - Disable Thermal / Disable Dynamic Island — partial-restore engine
// Mechanisms (verified from Nugget source, leminlimez, AGPL-3.0):
//     WTPartialRestoreTransport.swift (ported from

// MARK: - One restore target

/// One plist file to restore: everything the minimal
/// backup builder and the UI need for it.
struct PartialRestoreTarget {
    /// e.g. "Disable Thermal".
    let titleKey: String
    /// Restore domain, e.g. "DatabaseDomain".
    let domain: String
    /// Path inside the domain, e.g.
    /// "com.apple.xpc.launchd/disabled.plist".
    let relativePath: String
    /// The plist bytes to restore.
    let plistData: Data
    /// Manifest UserID for the file row.
    let userID: FullBackupTemplateID
    /// Manifest GroupID for the file row.
    let groupID: FullBackupTemplateID

    /// SHA-1 fileID of "domain-relativePath" — the blob
    /// name (FullBackupHash.fileID).
    var fileID: String { FullBackupHash.fileID(domain: domain, relativePath: relativePath) }

    // MARK: - The verified targets (legacy minimal-backup shape)

    /// Nugget thermal target: DatabaseDomain,
    /// com.apple.xpc.launchd/disabled.plist, owner 0/0.
    static func disableThermal() -> PartialRestoreTarget {
        let plist: [String: Any] = ["com.apple.thermalmonitord": true]
        let data = (try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)) ?? Data()
        return PartialRestoreTarget(
            titleKey: "Disable Thermal",
            domain: "DatabaseDomain",
            relativePath: "com.apple.xpc.launchd/disabled.plist",
            plistData: data,
            userID: .number(0),
            groupID: .number(0)
        )
    }

    static func enableThermalFallback() -> PartialRestoreTarget {
        let plist: [String: Any] = ["com.apple.thermalmonitord": false]
        let data = (try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)) ?? Data()
        return PartialRestoreTarget(
            titleKey: "Enable Thermal",
            domain: "DatabaseDomain",
            relativePath: "com.apple.xpc.launchd/disabled.plist",
            plistData: data,
            userID: .number(0),
            groupID: .number(0)
        )
    }

    static func enableThermalRestoring(savedPlist: Data) -> PartialRestoreTarget {
        PartialRestoreTarget(
            titleKey: "Enable Thermal",
            domain: "DatabaseDomain",
            relativePath: "com.apple.xpc.launchd/disabled.plist",
            plistData: savedPlist,
            userID: .number(0),
            groupID: .number(0)
        )
    }

    /// AGPL-3.0, v5.2.0):
    static func disableOTA() -> PartialRestoreTarget {
        let plist: [String: Any] = [
            "MobileAssetServerURL-com.apple.MobileAsset.MobileSoftwareUpdate.UpdateBrain": "https://mesu.apple.com/assets/tvOS16DeveloperSeed",
            "MobileAssetSUAllowOSVersionChange": false,
            "MobileAssetSUAllowSameVersionFullReplacement": false,
            "MobileAssetServerURL-com.apple.MobileAsset.RecoveryOSUpdate": "https://mesu.apple.com/assets/tvOS16DeveloperSeed",
            "MobileAssetServerURL-com.apple.MobileAsset.RecoveryOSUpdateBrain": "https://mesu.apple.com/assets/tvOS16DeveloperSeed",
            "MobileAssetServerURL-com.apple.MobileAsset.SoftwareUpdate": "https://mesu.apple.com/assets/tvOS16DeveloperSeed",
            "MobileAssetAssetAudience": "65254ac3-f331-4c19-8559-cbe22f5bc1a6",
        ]
        let data = (try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)) ?? Data()
        return PartialRestoreTarget(
            titleKey: "Disable OTA",
            domain: "ManagedPreferencesDomain",
            relativePath: "mobile/com.apple.MobileAsset.plist",
            plistData: data,
            userID: .number(501),
            groupID: .string("mobile")
        )
    }

    static func disableOTAReverting(savedPlist: Data) -> PartialRestoreTarget {
        PartialRestoreTarget(
            titleKey: "Disable OTA",
            domain: "ManagedPreferencesDomain",
            relativePath: "mobile/com.apple.MobileAsset.plist",
            plistData: savedPlist,
            userID: .number(501),
            groupID: .string("mobile")
        )
    }

    static func disableOTAFallback() -> PartialRestoreTarget {
        let plist: [String: Any] = [:]
        let data = (try? PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)) ?? Data()
        return PartialRestoreTarget(
            titleKey: "Disable OTA",
            domain: "ManagedPreferencesDomain",
            relativePath: "mobile/com.apple.MobileAsset.plist",
            plistData: data,
            userID: .number(501),
            groupID: .string("mobile")
        )
    }
}

// MARK: - Minimal one-file backup builder

enum MinimalBackupBuilder {

    enum BuildError: Error {
        case message(String)
    }

    static var rootURL: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("PartialRestores", isDirectory: true)
    }

    /// The <UDID>-edited dir for this target.
    static func editedDir(udid: String) -> URL {
        rootURL.appendingPathComponent("\(udid)-edited", isDirectory: true)
    }

    static func build(target: PartialRestoreTarget, udid: String) -> Result<URL, BuildError> {
        let dir = editedDir(udid: udid)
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
            "SystemDomainsVersion": "24.0",
        ]
        let manifest: [String: Any] = [
            "IsEncrypted": false,
            "Version": "10.0",
            "WasPasscodeSet": false,
            "SystemDomainsVersion": "24.0",
            "Lockdown": [String: Any](),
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
        // The blob: raw plist bytes at <xx>/<fileID>.
        let blobURL = dir
            .appendingPathComponent(String(target.fileID.prefix(2)), isDirectory: true)
            .appendingPathComponent(target.fileID)
        do {
            try fm.createDirectory(at: blobURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try target.plistData.write(to: blobURL, options: .atomic)
        } catch {
            return .failure(.message("Could not write the plist blob (\(error.localizedDescription))."))
        }
        // Manifest.db from scratch.
        switch writeManifestDB(dir: dir, target: target) {
        case .failure(let error): return .failure(error)
        case .success: break
        }
        return .success(dir)
    }

    private static func writeManifestDB(dir: URL, target: PartialRestoreTarget) -> Result<Void, BuildError> {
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
        let components = target.relativePath.split(separator: "/").dropLast().map(String.init)
        var running = ""
        for component in components {
            running = running.isEmpty ? component : running + "/" + component
            parentPaths.append(running)
        }
        for parent in parentPaths {
            inode += 1
            let fileID = FullBackupHash.fileID(domain: target.domain, relativePath: parent)
            let record: [String: Any] = [
                "Birth": NSNumber(value: unixNow),
                "Flags": NSNumber(value: 0),
                "GroupID": target.groupID.plistValue,
                "InodeNumber": NSNumber(value: inode),
                "LastModified": NSNumber(value: unixNow),
                "LastStatusChange": NSNumber(value: unixNow),
                "Mode": NSNumber(value: 0o40755),
                "ProtectionClass": NSNumber(value: 4),
                "RelativePath": parent,
                "Size": NSNumber(value: 0),
                "UserID": target.userID.plistValue,
            ]
            guard insertRow(handle: handle, fileID: fileID, domain: target.domain, relativePath: parent, flags: 2, record: record) else {
                _ = exec("ROLLBACK")
                return .failure(.message("Manifest.db: the folder row for \(target.domain)/\(parent) could not be written."))
            }
        }
        // The file row.
        inode += 1
        let record: [String: Any] = [
            "Birth": NSNumber(value: unixNow),
            "Flags": NSNumber(value: 0),
            "GroupID": target.groupID.plistValue,
            "InodeNumber": NSNumber(value: inode),
            "LastModified": NSNumber(value: unixNow),
            "LastStatusChange": NSNumber(value: unixNow),
            "Mode": NSNumber(value: 33188),
            "ProtectionClass": NSNumber(value: 4),
            "RelativePath": target.relativePath,
            "Size": NSNumber(value: target.plistData.count),
            "UserID": target.userID.plistValue,
        ]
        guard insertRow(handle: handle, fileID: target.fileID, domain: target.domain, relativePath: target.relativePath, flags: 1, record: record) else {
            _ = exec("ROLLBACK")
            return .failure(.message("Manifest.db: the file row for \(target.domain)/\(target.relativePath) could not be written."))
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

struct MessageError: Error {
    let message: String
}
