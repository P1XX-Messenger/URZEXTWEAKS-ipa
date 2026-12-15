import Foundation
import Combine
import Compression
import AirliftFFI

// MARK: - Deploy (targeted file replacement packages)

// MARK: Package model

struct DeployError: Error {
    let message: String
}

struct LoadedDeployFile {
    /// Canonical relative path inside the target container.
    let relativePath: String
    /// Where the payload lived inside the package.
    let source: String
    let data: Data
}

struct LoadedDeployPackage {
    let bundleID: String
    /// "Application" | "AppGroup" | "InternalDaemon"
    let scope: String
    let name: String?
    let files: [LoadedDeployFile]
}

// MARK: Receipts

struct DeployReceiptFile: Codable {
    var path: String
    var existedBefore: Bool
    var size: Int
    var status: String
}

struct DeployReceipt: Codable {
    var name: String?
    var bundleID: String
    var scope: String
    var containerPath: String
    var timestamp: String
    var files: [DeployReceiptFile]
    var backupUnavailable: Bool = false
}

struct DeployHistoryEntry: Identifiable {
    let folderName: String
    let folderURL: URL
    let receipt: DeployReceipt
    var id: String { folderName }
}

// MARK: Run results

struct DeployRunLine: Identifiable {
    let id = UUID()
    let path: String
    let ok: Bool
    let message: String
}

struct DeployRunResult {
    let lines: [DeployRunLine]
    let receiptFolderName: String?
    var noteKeys: [String] = []
    var succeeded: Int { lines.filter(\.ok).count }
    var failed: Int { lines.count - succeeded }
}

// MARK: - Deploy method (v8.0)

enum DeployMethod: String, CaseIterable, Identifiable {
    case normal
    case airlift

    var id: String { rawValue }

    /// The method offered first: Normal when it is available
    /// on this device, otherwise Airlift when it is.
    static var defaultMethod: DeployMethod {
        SupportInfo.normalDeployAvailable ? .normal : .airlift
    }
}

// MARK: - Manager

final class DeployManager: ObservableObject {
    static let scopes = ["Application", "AppGroup", "InternalDaemon"]

    @Published var isResolving = false
    @Published var resolvedContainerPath: String?
    @Published var resolveError: String?

    @Published var isDeploying = false
    @Published var lastResult: DeployRunResult?

    @Published var isRestoring = false
    @Published var restoreResult: DeployRunResult?

    // MARK: Package loading

    static func loadPackage(from url: URL) -> Result<LoadedDeployPackage, DeployError> {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory) else {
            return .failure(DeployError(message: "The picked item could not be found."))
        }

        let entries: [String: Data]
        if isDirectory.boolValue {
            switch readFolder(url) {
            case .failure(let error): return .failure(error)
            case .success(let dict): entries = dict
            }
        } else {
            guard let data = try? Data(contentsOf: url) else {
                return .failure(DeployError(message: "The picked file could not be read."))
            }
            switch zipEntries(from: data) {
            case .failure(let error): return .failure(error)
            case .success(let dict): entries = dict
            }
        }
        return buildPackage(entries: entries)
    }

    private static func readFolder(_ root: URL) -> Result<[String: Data], DeployError> {
        let base = root.standardizedFileURL
        guard let enumerator = FileManager.default.enumerator(
            at: base,
            includingPropertiesForKeys: [.isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return .failure(DeployError(message: "The picked folder could not be opened."))
        }
        var entries: [String: Data] = [:]
        for case let fileURL as URL in enumerator {
            let values = try? fileURL.resourceValues(forKeys: [.isRegularFileKey])
            guard values?.isRegularFile == true else { continue }
            let path = fileURL.standardizedFileURL.path
            guard path.hasPrefix(base.path + "/") else { continue }
            let relative = String(path.dropFirst(base.path.count + 1))
            guard let data = try? Data(contentsOf: fileURL) else {
                return .failure(DeployError(message: "A file in the folder could not be read: \(relative)"))
            }
            entries[normalizePackagePath(relative)] = data
        }
        return .success(entries)
    }

    private static func buildPackage(entries rawEntries: [String: Data]) -> Result<LoadedDeployPackage, DeployError> {
        // Drop archive noise (Finder metadata) before lookup.
        var entries: [String: Data] = [:]
        for (key, value) in rawEntries {
            if key.hasPrefix("__MACOSX/") { continue }
            if (key as NSString).lastPathComponent == ".DS_Store" { continue }
            entries[key] = value
        }

        guard let manifestData = entries["manifest.json"] else {
            return .failure(DeployError(message: "manifest.json is missing at the top level of the package."))
        }
        let parsed = try? JSONSerialization.jsonObject(with: manifestData)
        guard let manifest = parsed as? [String: Any] else {
            return .failure(DeployError(message: "manifest.json is not a valid JSON object."))
        }

        let bundleID = (manifest["bundleID"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleID.isEmpty else {
            return .failure(DeployError(message: "The manifest's bundleID is empty — a Deploy package must name exactly one target app."))
        }
        guard !bundleID.contains("/") && !bundleID.contains("..") else {
            return .failure(DeployError(message: "The manifest's bundleID is not a valid identifier: \(bundleID)"))
        }

        let scope = (manifest["scope"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard scopes.contains(scope) else {
            return .failure(DeployError(message: "The manifest's scope is unknown: \"\(scope)\" — it must be Application, AppGroup or InternalDaemon."))
        }

        // File list: the "files" array, or the single-file
        // shorthand ("relativePath" + "file").
        var specs: [(path: String, source: String)] = []
        if let files = manifest["files"] as? [[String: Any]] {
            for entry in files {
                guard let path = entry["path"] as? String, let source = entry["source"] as? String else {
                    return .failure(DeployError(message: "Every entry in the manifest's files list needs both a \"path\" and a \"source\"."))
                }
                specs.append((path, source))
            }
        } else if let relativePath = manifest["relativePath"] as? String,
                  let file = manifest["file"] as? String {
            specs.append((relativePath, file))
        }
        guard !specs.isEmpty else {
            return .failure(DeployError(message: "The manifest lists no files — nothing to deploy."))
        }

        var files: [LoadedDeployFile] = []
        for spec in specs {
            guard let relativePath = cleanRelativePath(spec.path) else {
                return .failure(DeployError(message: "Invalid target path in the manifest: \"\(spec.path)\" — target paths must be relative, non-empty and contain no \"..\" component."))
            }
            let sourceKey = normalizePackagePath(spec.source)
            guard let data = entries[sourceKey] else {
                return .failure(DeployError(message: "The payload file \"\(spec.source)\" is missing from the package."))
            }
            files.append(LoadedDeployFile(relativePath: relativePath, source: spec.source, data: data))
        }

        let name = (manifest["name"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        print("[Deploy] package loaded: \(name ?? bundleID) — \(bundleID), scope \(scope), \(files.count) file(s)")
        return .success(LoadedDeployPackage(bundleID: bundleID, scope: scope, name: name, files: files))
    }

    private static func normalizePackagePath(_ path: String) -> String {
        var result = path.replacingOccurrences(of: "\\", with: "/")
        while result.hasPrefix("./") { result = String(result.dropFirst(2)) }
        while result.hasPrefix("/") { result = String(result.dropFirst()) }
        return result
    }

    static func cleanRelativePath(_ path: String) -> String? {
        let normalized = path.replacingOccurrences(of: "\\", with: "/")
        guard !normalized.hasPrefix("/") else { return nil }
        var components: [String] = []
        for component in normalized.split(separator: "/", omittingEmptySubsequences: true) {
            if component == ".." { return nil }
            if component == "." { continue }
            components.append(String(component))
        }
        guard !components.isEmpty else { return nil }
        return components.joined(separator: "/")
    }

    // MARK: Minimal ZIP reader (read-only)

    static func zipEntries(from data: Data) -> Result<[String: Data], DeployError> {
        let bytes = [UInt8](data)
        func u16(_ offset: Int) -> Int {
            Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8)
        }
        func u32(_ offset: Int) -> Int {
            Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8) | (Int(bytes[offset + 2]) << 16) | (Int(bytes[offset + 3]) << 24)
        }
        guard bytes.count >= 22 else {
            return .failure(DeployError(message: "The file is too small to be a ZIP archive."))
        }

        // End of central directory: search the tail window
        // (the record is 22 bytes plus an optional comment).
        var eocd = -1
        var i = bytes.count - 22
        let windowStart = max(0, bytes.count - 65_558)
        while i >= windowStart {
            if bytes[i] == 0x50, bytes[i + 1] == 0x4B, bytes[i + 2] == 0x05, bytes[i + 3] == 0x06 {
                eocd = i
                break
            }
            i -= 1
        }
        guard eocd >= 0 else {
            return .failure(DeployError(message: "No ZIP end-of-central-directory record was found — this is not a ZIP archive."))
        }
        let entryCount = u16(eocd + 10)
        let cdSize = u32(eocd + 12)
        let cdOffset = u32(eocd + 16)
        if entryCount == 0xFFFF || cdSize == 0xFFFF_FFFF || cdOffset == 0xFFFF_FFFF {
            return .failure(DeployError(message: "ZIP64 archives are not supported."))
        }

        var result: [String: Data] = [:]
        var p = cdOffset
        for _ in 0..<entryCount {
            guard p + 46 <= bytes.count, u32(p) == 0x0201_4B50 else {
                return .failure(DeployError(message: "The archive's central directory is damaged."))
            }
            let flags = u16(p + 8)
            let method = u16(p + 10)
            let compSize = u32(p + 20)
            let uncompSize = u32(p + 24)
            let nameLength = u16(p + 28)
            let extraLength = u16(p + 30)
            let commentLength = u16(p + 32)
            let localOffset = u32(p + 42)
            guard p + 46 + nameLength <= bytes.count else {
                return .failure(DeployError(message: "The archive's central directory is damaged."))
            }
            let name = String(bytes: bytes[(p + 46)..<(p + 46 + nameLength)], encoding: .utf8) ?? ""
            p += 46 + nameLength + extraLength + commentLength

            if name.hasSuffix("/") { continue } // directory entry
            if flags & 0x1 != 0 {
                return .failure(DeployError(message: "Encrypted archives are not supported (entry \"\(name)\")."))
            }
            if compSize == 0xFFFF_FFFF || uncompSize == 0xFFFF_FFFF {
                return .failure(DeployError(message: "ZIP64 archives are not supported (entry \"\(name)\")."))
            }
            guard uncompSize <= 268_435_456 else {
                return .failure(DeployError(message: "The entry \"\(name)\" is too large (\(uncompSize) bytes)."))
            }
            guard localOffset + 30 <= bytes.count, u32(localOffset) == 0x0403_4B50 else {
                return .failure(DeployError(message: "The archive's local header for \"\(name)\" is damaged."))
            }
            let localNameLength = u16(localOffset + 26)
            let localExtraLength = u16(localOffset + 28)
            let dataStart = localOffset + 30 + localNameLength + localExtraLength
            guard dataStart + compSize <= bytes.count else {
                return .failure(DeployError(message: "The archive's data for \"\(name)\" is truncated."))
            }
            let compressed = Data(bytes[dataStart..<(dataStart + compSize)])
            switch method {
            case 0:
                guard compressed.count == uncompSize else {
                    return .failure(DeployError(message: "The stored entry \"\(name)\" has a size mismatch."))
                }
                result[normalizePackagePath(name)] = compressed
            case 8:
                guard let inflated = inflate(compressed, expectedSize: uncompSize) else {
                    return .failure(DeployError(message: "The deflated entry \"\(name)\" could not be decompressed."))
                }
                result[normalizePackagePath(name)] = inflated
            default:
                return .failure(DeployError(message: "Unsupported compression method \(method) for \"\(name)\" — only stored and deflated entries are supported."))
            }
        }
        return .success(result)
    }

    /// ZIP deflate is a raw deflate stream, which is what the
    /// Compression framework's COMPRESSION_ZLIB decoder reads.
    private static func inflate(_ compressed: Data, expectedSize: Int) -> Data? {
        if expectedSize == 0 { return Data() }
        guard !compressed.isEmpty else { return nil }
        let dst = UnsafeMutablePointer<UInt8>.allocate(capacity: expectedSize)
        defer { dst.deallocate() }
        let written = compressed.withUnsafeBytes { raw -> Int in
            guard let base = raw.baseAddress else { return 0 }
            return compression_decode_buffer(
                dst, expectedSize,
                base.assumingMemoryBound(to: UInt8.self), compressed.count,
                nil, COMPRESSION_ZLIB
            )
        }
        guard written == expectedSize else { return nil }
        return Data(bytes: dst, count: written)
    }

    // MARK: Backup store

    static func storeRootURL() -> URL? {
        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroupResolver.resolvedGroup) else {
            print("[Deploy] App Group container unavailable — no backup store.")
            return nil
        }
        return groupURL.appendingPathComponent("DeployBackups", isDirectory: true)
    }

    private static func timestampStamp() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return formatter.string(from: Date())
    }

    // MARK: Resolution

    func resolveTarget(package: LoadedDeployPackage, containers: [AppContainer], viaAirlift: Bool = false) {
        resolvedContainerPath = nil
        resolveError = nil

        if package.scope == "Application" {
            // Exact scan match first.
            if let match = containers.first(where: { $0.bundleID == package.bundleID }) {
                resolvedContainerPath = match.path
                print("[Deploy] resolved \(package.bundleID) -> \(match.path)")
                return
            }
            let prefixed = containers.filter { $0.bundleID.hasPrefix(package.bundleID + ".") }
            if prefixed.count == 1, let match = prefixed.first {
                resolvedContainerPath = match.path
                print("[Deploy] resolved \(package.bundleID) -> \(match.path) (team-suffixed identifier)")
                return
            }
            let target = package.bundleID
            isResolving = true
            print("[Deploy] no scan match for \(target) — enumerating the Application containers root directly…")
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                var found = Self.findContainer(root: AppDataManager.rootPath, identifier: target)
                if found == nil, viaAirlift {
                    print("[Deploy] direct enumeration found nothing for \(target) — trying the Airlift tunnel lookup…")
                    found = Self.findContainerViaAirlift(bundleID: target)
                }
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.isResolving = false
                    if let found {
                        self.resolvedContainerPath = found
                        print("[Deploy] resolved \(target) -> \(found) (direct enumeration)")
                    } else if viaAirlift {
                        self.resolveError = "Target container not found for \(target) — not in the local scan and the Airlift tunnel lookup failed too."
                        print("[Deploy] no Application container matches \(target) — not in the scan, not in a direct enumeration, not over the tunnel")
                    } else {
                        self.resolveError = "Target container not found for \(target)"
                        print("[Deploy] no Application container matches \(target) — not in the scan and not in a direct enumeration")
                    }
                }
            }
            return
        }

        let root = package.scope == "AppGroup"
            ? "/var/mobile/Containers/Shared/AppGroup"
            : "/var/mobile/Containers/Data/System"
        isResolving = true
        print("[Deploy] resolving \(package.bundleID) under \(root) (pathleak)…")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let found = Self.findContainer(root: root, identifier: package.bundleID)
            DispatchQueue.main.async {
                guard let self else { return }
                self.isResolving = false
                if let found {
                    self.resolvedContainerPath = found
                    print("[Deploy] resolved \(package.bundleID) -> \(found)")
                } else if viaAirlift {
                    self.resolveError = "Target container not found for \(package.bundleID) — Airlift cannot look up \(package.scope) targets over the tunnel (only Application targets); the local container scan must find it."
                    print("[Deploy] no container under \(root) matches \(package.bundleID) — Airlift has no resolver for this scope")
                } else {
                    self.resolveError = "Target container not found for \(package.bundleID)"
                    print("[Deploy] no container under \(root) matches \(package.bundleID)")
                }
            }
        }
    }

    static func findContainerViaAirlift(bundleID: String) -> String? {
        guard PairingStore.hasPairingFile else { return nil }
        "10.7.0.1".withCString { _ = al_set_target_host($0) }
        let pairingPath = PairingController.pairingFilePath()
        var outContainer: UnsafeMutablePointer<CChar>? = nil
        var outError: UnsafeMutablePointer<CChar>? = nil
        let rc = pairingPath.withCString { pairC in
            bundleID.withCString { idC in
                al_find_app_container(pairC, idC, nil, nil, &outContainer, &outError)
            }
        }
        if let p = outError {
            print("[Deploy] Airlift container lookup error: \(String(validatingUTF8: p) ?? "rc=\(rc)")")
            al_string_free(p)
        }
        guard rc == 0, let c = outContainer else {
            if let c = outContainer { al_string_free(c) }
            return nil
        }
        let path = String(cString: c)
        al_string_free(c)
        print("[Deploy] Airlift container lookup for \(bundleID) -> \(path)")
        return path.isEmpty ? nil : path
    }

    static func findContainer(root: String, identifier: String) -> String? {
        let children = wtPathleakChildren(root) ?? []
        for child in children {
            if (child as NSString).lastPathComponent == identifier {
                return child
            }
            if wtContainerIdentifier(atPath: child) == identifier {
                return child
            }
        }
        return nil
    }

    // MARK: Execution

    func deploy(package: LoadedDeployPackage) {
        guard let containerPath = resolvedContainerPath, !isDeploying else { return }
        isDeploying = true
        lastResult = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.performDeploy(package: package, containerPath: containerPath)
            DispatchQueue.main.async {
                self?.isDeploying = false
                self?.lastResult = result
                if result.succeeded > 0 {
                    AppDataManager.shared.invalidateScanCache()
                }
            }
        }
    }

    // MARK: Deploy via Airlift

    func deployViaAirlift(package: LoadedDeployPackage) {
        guard let containerPath = resolvedContainerPath, !isDeploying else { return }
        guard TransportGate.check().isReady else {
            lastResult = DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "Deploy via Airlift needs the pairing file and the VPN tunnel — fix the transport card above, then try again.")],
                receiptFolderName: nil
            )
            return
        }
        isDeploying = true
        lastResult = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.performDeployViaAirlift(package: package, containerPath: containerPath)
            DispatchQueue.main.async {
                self?.isDeploying = false
                self?.lastResult = result
                if result.succeeded > 0 {
                    AppDataManager.shared.invalidateScanCache()
                }
            }
        }
    }

    private static func performDeployViaAirlift(package: LoadedDeployPackage, containerPath: String) -> DeployRunResult {
        guard let storeRoot = storeRootURL() else {
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The App Group container is unavailable, so there is no backup store — nothing was deployed.")],
                receiptFolderName: nil
            )
        }
        let folderName = "\(timestampStamp())-\(package.bundleID.replacingOccurrences(of: "/", with: "_"))"
        let backupDir = storeRoot.appendingPathComponent(folderName, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: backupDir, withIntermediateDirectories: true)
        } catch {
            print("[Deploy] Airlift: could not create the backup folder \(backupDir.path): \(error)")
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The backup folder could not be created — nothing was deployed.")],
                receiptFolderName: nil
            )
        }

        let handle = consumeExtension(containerPath)
        let hadGrant = handle > 0
        print("[Deploy] Airlift grant for \(containerPath) -> \(handle)")
        defer { if hadGrant { releaseExtension(handle) } }
        let backupUnavailable = !hadGrant

        var existedBefore: [String: Bool] = [:]
        var backupError: [String: String] = [:]
        if hadGrant {
            for file in package.files {
                let destPath = (containerPath as NSString).appendingPathComponent(file.relativePath)
                let existed = FileManager.default.fileExists(atPath: destPath)
                existedBefore[file.relativePath] = existed
                guard existed else { continue }
                let backupPath = backupDir.appendingPathComponent(file.relativePath).path
                do {
                    try FileManager.default.createDirectory(atPath: (backupPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(atPath: destPath, toPath: backupPath)
                    print("[Deploy] Airlift backed up \(file.relativePath)")
                } catch {
                    backupError[file.relativePath] = error.localizedDescription
                    print("[Deploy] Airlift backup failed for \(file.relativePath): \(error) — this file will not be deployed")
                }
            }
        }
        let deployableFiles = package.files.filter { backupError[$0.relativePath] == nil }

        let writableFiles = deployableFiles.filter { !($0.relativePath as NSString).lastPathComponent.hasPrefix(".") }
        let unsupportedFiles = deployableFiles.filter { ($0.relativePath as NSString).lastPathComponent.hasPrefix(".") }

        "10.7.0.1".withCString { _ = al_set_target_host($0) }
        let pairingPath = PairingController.pairingFilePath()
        var groups: [String: [LoadedDeployFile]] = [:]
        for file in writableFiles {
            let parent = (file.relativePath as NSString).deletingLastPathComponent
            groups[parent, default: []].append(file)
        }
        var canaryDetail: [String: String] = [:]
        var canaryFailedParents: Set<String> = []
        for parent in groups.keys.sorted() {
            let targetDir = parent.isEmpty ? containerPath : (containerPath as NSString).appendingPathComponent(parent)
            let ffiTargetDir = airliftTargetPath(targetDir)
            let canary = airliftCanaryConfirmed(targetDir: ffiTargetDir, pairingPath: pairingPath)
            print("[Deploy] Airlift canary for \(parent.isEmpty ? "(container root)" : parent) -> \(ffiTargetDir): \(canary.confirmed ? "confirmed" : "NOT confirmed") (\(canary.detail))")
            if canary.confirmed { continue }
            canaryFailedParents.insert(parent)
            canaryDetail[parent] = canary.detail
        }
        let canaryFailedFiles = writableFiles.filter { canaryFailedParents.contains(($0.relativePath as NSString).deletingLastPathComponent) }

        var clearError: [String: String] = [:]
        var clearedFiles: Set<String> = []
        if hadGrant {
            for file in writableFiles where existedBefore[file.relativePath] == true {
                let parent = (file.relativePath as NSString).deletingLastPathComponent
                guard !canaryFailedParents.contains(parent) else { continue }
                let destPath = (containerPath as NSString).appendingPathComponent(file.relativePath)
                guard FileManager.default.fileExists(atPath: destPath) else { continue }
                do {
                    try FileManager.default.removeItem(atPath: destPath)
                    clearedFiles.insert(file.relativePath)
                    print("[Deploy] Airlift cleared existing file \(file.relativePath) before writing")
                } catch {
                    clearError[file.relativePath] = error.localizedDescription
                    print("[Deploy] Airlift could not clear \(file.relativePath): \(error) — this file will not be deployed")
                }
            }
        }
        let writableAfterClear = writableFiles.filter { clearError[$0.relativePath] == nil && !canaryFailedParents.contains(($0.relativePath as NSString).deletingLastPathComponent) }

        var rc: Int32 = 0
        var ffiError: String? = nil
        if !writableAfterClear.isEmpty {
            for parent in groups.keys.sorted() {
                guard !canaryFailedParents.contains(parent) else { continue }
                let groupFiles = (groups[parent] ?? []).filter { clearError[$0.relativePath] == nil }
                guard !groupFiles.isEmpty else { continue }
                guard let flatStageDir = stageFlatFilesForAirlift(groupFiles) else {
                    if rc == 0 { rc = 1 }
                    if ffiError == nil { ffiError = "The payloads could not be staged for the Airlift write" }
                    print("[Deploy] Airlift staging failed for folder \(parent.isEmpty ? "(container root)" : parent)")
                    continue
                }
                defer { try? FileManager.default.removeItem(at: flatStageDir) }
                let targetDir = parent.isEmpty ? containerPath : (containerPath as NSString).appendingPathComponent(parent)
                let ffiTargetDir = airliftTargetPath(targetDir)
                var callError: UnsafeMutablePointer<CChar>? = nil
                let callRc = pairingPath.withCString { pairC in
                    flatStageDir.path.withCString { srcC in
                        ffiTargetDir.withCString { tgtC in
                            al_exploit_write_dir(pairC, srcC, tgtC, nil, nil, &callError)
                        }
                    }
                }
                if let p = callError {
                    if ffiError == nil { ffiError = String(validatingUTF8: p) }
                    al_string_free(p)
                }
                print("[Deploy] Airlift write_dir rc=\(callRc) for \(parent.isEmpty ? "(container root)" : parent) (\(groupFiles.count) file(s)) -> \(ffiTargetDir)")
                if rc == 0 { rc = callRc }
            }
        }
        print("[Deploy] Airlift write rc=\(rc) for \(containerPath)\(ffiError.map { " — \($0)" } ?? "")")

        var lines: [DeployRunLine] = []
        var receiptFiles: [DeployReceiptFile] = []
        var noteKeys: [String] = []
        // Files whose backup failed were never staged and never
        // written — they fail here, honestly.
        for file in package.files where backupError[file.relativePath] != nil {
            lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Backup failed: \(backupError[file.relativePath] ?? "") — not deployed"))
            receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: true, size: file.data.count, status: "failed"))
        }
        for file in unsupportedFiles {
            lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Hidden files cannot be written via Airlift — the exploit skips files whose name starts with '.'"))
            receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: existedBefore[file.relativePath] ?? false, size: file.data.count, status: "failed"))
        }
        for file in package.files where clearError[file.relativePath] != nil {
            lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Could not clear the existing file before writing: \(clearError[file.relativePath] ?? "") — the original was left untouched"))
            receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: true, size: file.data.count, status: "failed"))
        }
        for file in canaryFailedFiles {
            let parent = (file.relativePath as NSString).deletingLastPathComponent
            lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Airlift check failed for \(parent.isEmpty ? "the container root" : parent): \(canaryDetail[parent] ?? "write not confirmed") — nothing was written"))
            receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: existedBefore[file.relativePath] ?? false, size: file.data.count, status: "failed"))
        }
        func restoreNote(for file: LoadedDeployFile) -> String? {
            guard existedBefore[file.relativePath] == true,
                  clearedFiles.contains(file.relativePath) else { return nil }
            let backupPath = backupDir.appendingPathComponent(file.relativePath).path
            let destPath = (containerPath as NSString).appendingPathComponent(file.relativePath)
            guard FileManager.default.fileExists(atPath: backupPath) else { return nil }
            do {
                if FileManager.default.fileExists(atPath: destPath) {
                    try FileManager.default.removeItem(atPath: destPath)
                }
                try FileManager.default.copyItem(atPath: backupPath, toPath: destPath)
                print("[Deploy] Airlift restored \(file.relativePath) from backup after the write did not land")
                return "the original was restored from backup"
            } catch {
                print("[Deploy] Airlift could NOT restore \(file.relativePath) from backup: \(error)")
                return "the original could not be restored automatically — restore it from Deploy History"
            }
        }
        if rc != 0 {
            for file in writableAfterClear {
                let note = restoreNote(for: file).map { " — \($0)" } ?? ""
                lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Airlift write failed: \(ffiError ?? "exploit error (rc=\(rc))")\(note)"))
                receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: existedBefore[file.relativePath] ?? false, size: file.data.count, status: "failed"))
            }
        } else {
            if backupUnavailable {
                noteKeys.append("No backup was made — the target container could not be read, so files this deploy replaced cannot be restored from Deploy History.")
            }
            if !hadGrant {
                noteKeys.append("Airlift wrote the files, but they could not be verified on-device — the exploit reported success.")
            }
            for file in writableAfterClear {
                let destPath = (containerPath as NSString).appendingPathComponent(file.relativePath)
                let existed = existedBefore[file.relativePath] ?? false
                if hadGrant {
                    let size = (try? FileManager.default.attributesOfItem(atPath: destPath))?[.size] as? NSNumber
                    if size?.int64Value == Int64(file.data.count) {
                        lines.append(DeployRunLine(path: file.relativePath, ok: true, message: existed
                            ? "Replaced (\(wtFormatSize(Int64(file.data.count))))"
                            : "Created (\(wtFormatSize(Int64(file.data.count))))"))
                    } else {
                        let found = size?.int64Value
                        print("[Deploy] Airlift size check \(file.relativePath): expected \(file.data.count) bytes, found \(found.map { "\($0) bytes" } ?? "no file")")
                        let note = restoreNote(for: file).map { " — \($0)" } ?? ""
                        lines.append(DeployRunLine(path: file.relativePath, ok: false, message: "Size check failed after writing\(note)"))
                    }
                    receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: existed, size: file.data.count, status: lines.last?.ok == true ? "ok" : "failed"))
                } else {
                    lines.append(DeployRunLine(path: file.relativePath, ok: true, message: "Sent via Airlift"))
                    receiptFiles.append(DeployReceiptFile(path: file.relativePath, existedBefore: false, size: file.data.count, status: "ok"))
                }
                print("[Deploy] Airlift \(file.relativePath): \(lines.last?.ok == true ? "ok" : "FAILED") — \(lines.last?.message ?? "")")
            }
        }

        let receipt = DeployReceipt(
            name: package.name,
            bundleID: package.bundleID,
            scope: package.scope,
            containerPath: containerPath,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            files: receiptFiles,
            backupUnavailable: backupUnavailable
        )
        let receiptURL = backupDir.appendingPathComponent("receipt.json")
        if let receiptData = try? JSONEncoder().encode(receipt) {
            try? receiptData.write(to: receiptURL)
            print("[Deploy] Airlift receipt written to \(receiptURL.path)")
        } else {
            print("[Deploy] WARNING: the Airlift receipt could not be written — this deploy will not appear in Deploy History.")
        }

        var result = DeployRunResult(lines: lines, receiptFolderName: folderName)
        result.noteKeys = noteKeys
        return result
    }

    static func airliftTargetPath(_ path: String) -> String {
        if path.hasPrefix("/private/var/") {
            return "/var/" + path.dropFirst("/private/var/".count)
        }
        return path
    }

    static func airliftCanaryConfirmed(targetDir: String, pairingPath: String) -> (confirmed: Bool, detail: String) {
        var outJSON: UnsafeMutablePointer<CChar>? = nil
        var outError: UnsafeMutablePointer<CChar>? = nil
        let rc = pairingPath.withCString { pairC in
            targetDir.withCString { tgtC in
                al_exploit_run(pairC, tgtC, nil, nil, &outJSON, &outError)
            }
        }
        defer {
            if let p = outJSON { al_string_free(p) }
            if let p = outError { al_string_free(p) }
        }
        if rc != 0 {
            let err = outError.flatMap { String(validatingUTF8: $0) } ?? "exploit error (rc=\(rc))"
            return (false, err)
        }
        guard let jsonStr = outJSON.flatMap({ String(validatingUTF8: $0) }),
              let data = jsonStr.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return (false, "canary returned unreadable JSON")
        }
        let ok = obj["ok"] as? Bool ?? false
        let exact = obj["exactBytesRecovered"] as? Bool ?? false
        return (ok && exact, "ok=\(ok) exactBytesRecovered=\(exact)")
    }

    private static func stageFlatFilesForAirlift(_ files: [LoadedDeployFile]) -> URL? {
        let stageDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("airlift_deploy_\(UUID().uuidString)", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: stageDir, withIntermediateDirectories: true)
            for file in files {
                let leaf = (file.relativePath as NSString).lastPathComponent
                try file.data.write(to: stageDir.appendingPathComponent(leaf))
            }
            return stageDir
        } catch {
            print("[Deploy] Airlift staging failed: \(error)")
            try? FileManager.default.removeItem(at: stageDir)
            return nil
        }
    }

    private static func performDeploy(package: LoadedDeployPackage, containerPath: String) -> DeployRunResult {
        guard let storeRoot = storeRootURL() else {
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The App Group container is unavailable, so there is no backup store — nothing was deployed.")],
                receiptFolderName: nil
            )
        }
        let folderName = "\(timestampStamp())-\(package.bundleID.replacingOccurrences(of: "/", with: "_"))"
        let backupDir = storeRoot.appendingPathComponent(folderName, isDirectory: true)

        let handle = consumeExtension(containerPath)
        print("[Deploy] grant for \(containerPath) -> \(handle)")
        guard handle > 0 else {
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The sandbox extension for the target container was refused (code \(handle)) — nothing was deployed.")],
                receiptFolderName: nil
            )
        }
        defer { releaseExtension(handle) }

        do {
            try FileManager.default.createDirectory(at: backupDir, withIntermediateDirectories: true)
        } catch {
            print("[Deploy] could not create the backup folder \(backupDir.path): \(error)")
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The backup folder could not be created — nothing was deployed.")],
                receiptFolderName: nil
            )
        }

        var lines: [DeployRunLine] = []
        var receiptFiles: [DeployReceiptFile] = []
        for file in package.files {
            let destPath = (containerPath as NSString).appendingPathComponent(file.relativePath)
            let existed = FileManager.default.fileExists(atPath: destPath)
            var ok = true
            var message = ""

            let parent = (destPath as NSString).deletingLastPathComponent
            do {
                try FileManager.default.createDirectory(atPath: parent, withIntermediateDirectories: true)
            } catch {
                ok = false
                message = "Could not create the folder: \(error.localizedDescription)"
            }

            if ok && existed {
                let backupPath = backupDir.appendingPathComponent(file.relativePath).path
                do {
                    try FileManager.default.createDirectory(atPath: (backupPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                    try FileManager.default.copyItem(atPath: destPath, toPath: backupPath)
                    print("[Deploy] backed up \(file.relativePath)")
                } catch {
                    ok = false
                    message = "Backup failed: \(error.localizedDescription)"
                }
            }

            if ok {
                if writeDataInPlace(path: destPath, data: file.data) {
                    let size = (try? FileManager.default.attributesOfItem(atPath: destPath))?[.size] as? NSNumber
                    if size?.int64Value == Int64(file.data.count) {
                        message = existed
                            ? "Replaced (\(wtFormatSize(Int64(file.data.count))))"
                            : "Created (\(wtFormatSize(Int64(file.data.count))))"
                    } else {
                        ok = false
                        message = "Size check failed after writing"
                    }
                } else {
                    ok = false
                    message = "Write failed"
                }
            }

            lines.append(DeployRunLine(path: file.relativePath, ok: ok, message: message))
            receiptFiles.append(DeployReceiptFile(
                path: file.relativePath,
                existedBefore: existed,
                size: file.data.count,
                status: ok ? "ok" : "failed"
            ))
            print("[Deploy] \(file.relativePath): \(ok ? "ok" : "FAILED") — \(message)")
        }

        let receipt = DeployReceipt(
            name: package.name,
            bundleID: package.bundleID,
            scope: package.scope,
            containerPath: containerPath,
            timestamp: ISO8601DateFormatter().string(from: Date()),
            files: receiptFiles
        )
        let receiptURL = backupDir.appendingPathComponent("receipt.json")
        if let receiptData = try? JSONEncoder().encode(receipt) {
            try? receiptData.write(to: receiptURL)
            print("[Deploy] receipt written to \(receiptURL.path)")
        } else {
            print("[Deploy] WARNING: the receipt could not be written — this deploy will not appear in Deploy History.")
        }

        return DeployRunResult(lines: lines, receiptFolderName: folderName)
    }

    static func writeDataInPlace(path: String, data: Data) -> Bool {
        let files = FileManager.default
        if !files.fileExists(atPath: path) {
            return files.createFile(atPath: path, contents: data)
        }
        guard let handle = FileHandle(forWritingAtPath: path) else { return false }
        do {
            try handle.truncate(atOffset: 0)
            try handle.write(contentsOf: data)
            try handle.synchronize()
            try handle.close()
            return true
        } catch {
            try? handle.close()
            return false
        }
    }

    // MARK: History & restore

    static func loadHistory() -> [DeployHistoryEntry] {
        guard let storeRoot = storeRootURL(),
              let names = try? FileManager.default.contentsOfDirectory(atPath: storeRoot.path) else {
            return []
        }
        var entries: [DeployHistoryEntry] = []
        for name in names {
            let folder = storeRoot.appendingPathComponent(name, isDirectory: true)
            let receiptURL = folder.appendingPathComponent("receipt.json")
            guard let data = try? Data(contentsOf: receiptURL),
                  let receipt = try? JSONDecoder().decode(DeployReceipt.self, from: data) else {
                continue
            }
            entries.append(DeployHistoryEntry(folderName: name, folderURL: folder, receipt: receipt))
        }
        // Folder names start with a sortable timestamp, so a
        // descending name sort is newest first.
        return entries.sorted { $0.folderName > $1.folderName }
    }

    func restore(entry: DeployHistoryEntry, containers: [AppContainer]) {
        guard !isRestoring else { return }
        isRestoring = true
        restoreResult = nil
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let result = Self.performRestore(entry: entry, containers: containers)
            DispatchQueue.main.async {
                self?.isRestoring = false
                self?.restoreResult = result
                if result.succeeded > 0 {
                    AppDataManager.shared.invalidateScanCache()
                }
            }
        }
    }

    private static func performRestore(entry: DeployHistoryEntry, containers: [AppContainer]) -> DeployRunResult {
        let receipt = entry.receipt
        print("[Deploy] restore of \(entry.folderName) started (\(receipt.bundleID), scope \(receipt.scope))")

        if receipt.backupUnavailable {
            print("[Deploy] restore refused — receipt \(entry.folderName) has no backup (Airlift could not read the originals)")
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "No backup was made for this deploy (Airlift on iOS 17/18 cannot read the originals), so nothing can be restored automatically.")],
                receiptFolderName: nil
            )
        }

        var containerPath = receipt.containerPath
        var isDirectory: ObjCBool = false
        let recordedExists = FileManager.default.fileExists(atPath: containerPath, isDirectory: &isDirectory) && isDirectory.boolValue
        if !recordedExists {
            print("[Deploy] recorded container \(containerPath) no longer exists — re-resolving by bundle ID")
            let resolved: String?
            switch receipt.scope {
            case "Application":
                resolved = containers.first(where: { $0.bundleID == receipt.bundleID })?.path
            case "AppGroup":
                resolved = findContainer(root: "/var/mobile/Containers/Shared/AppGroup", identifier: receipt.bundleID)
            default:
                resolved = findContainer(root: "/var/mobile/Containers/Data/System", identifier: receipt.bundleID)
            }
            guard let resolved else {
                return DeployRunResult(
                    lines: [DeployRunLine(path: "", ok: false, message: "Target container not found for \(receipt.bundleID) — the recorded container is gone and re-resolution found nothing. For Application scope, open App Data and let the container scan finish, then restore again.")],
                    receiptFolderName: nil
                )
            }
            containerPath = resolved
            print("[Deploy] re-resolved \(receipt.bundleID) -> \(containerPath)")
        }

        let handle = consumeExtension(containerPath)
        print("[Deploy] grant for restore on \(containerPath) -> \(handle)")
        guard handle > 0 else {
            return DeployRunResult(
                lines: [DeployRunLine(path: "", ok: false, message: "The sandbox extension for the target container was refused (code \(handle)) — nothing was restored.")],
                receiptFolderName: nil
            )
        }
        defer { releaseExtension(handle) }

        var lines: [DeployRunLine] = []
        for file in receipt.files {
            let destPath = (containerPath as NSString).appendingPathComponent(file.path)
            var ok = true
            var message = ""
            if file.existedBefore {
                let backupPath = entry.folderURL.appendingPathComponent(file.path).path
                if let data = try? Data(contentsOf: URL(fileURLWithPath: backupPath)) {
                    do {
                        try FileManager.default.createDirectory(atPath: (destPath as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
                    } catch {
                        ok = false
                        message = "Could not create the folder: \(error.localizedDescription)"
                    }
                    if ok {
                        if writeDataInPlace(path: destPath, data: data) {
                            message = "Restored (\(wtFormatSize(Int64(data.count))))"
                        } else {
                            ok = false
                            message = "Write failed"
                        }
                    }
                } else {
                    ok = false
                    message = "The backup copy is missing"
                }
            } else {
                // The deploy created this file; restoring
                // removes it again.
                if FileManager.default.fileExists(atPath: destPath) {
                    do {
                        try FileManager.default.removeItem(atPath: destPath)
                        message = "Removed (created by the deploy)"
                    } catch {
                        ok = false
                        message = "Could not remove the file: \(error.localizedDescription)"
                    }
                } else {
                    message = "Already absent (created by the deploy)"
                }
            }
            lines.append(DeployRunLine(path: file.path, ok: ok, message: message))
            print("[Deploy] restore \(file.path): \(ok ? "ok" : "FAILED") — \(message)")
        }
        return DeployRunResult(lines: lines, receiptFolderName: nil)
    }
}

// MARK: - Package store & builder support

struct StoredDeployPackageFile: Identifiable {
    let id = UUID()
    /// File name inside the package folder (the manifest's
    /// "source"); payloads sit next to manifest.json.
    var payloadName: String
    /// Where the file goes inside the target container (the
    /// manifest's "path"); editable in the builder.
    var destinationPath: String
    /// Payload size in bytes, for display.
    var size: Int
}

struct StoredDeployPackage: Identifiable {
    /// The folder name inside DeployPackages/.
    let id: String
    let folderURL: URL
    var name: String?
    var bundleID: String
    /// "Application" | "AppGroup" | "InternalDaemon"
    var scope: String
    var files: [StoredDeployPackageFile]

    var displayName: String {
        if let name, !name.isEmpty { return name }
        return bundleID.isEmpty ? "Untitled package" : bundleID
    }
}

extension DeployManager {

    // MARK: Store location

    static func packageStoreRootURL() -> URL? {
        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: AppGroupResolver.resolvedGroup) else {
            print("[Deploy] App Group container unavailable — no package store.")
            return nil
        }
        return groupURL.appendingPathComponent("DeployPackages", isDirectory: true)
    }

    // MARK: Listing

    static func loadStoredPackages() -> [StoredDeployPackage] {
        guard let root = packageStoreRootURL(),
              let names = try? FileManager.default.contentsOfDirectory(atPath: root.path) else {
            return []
        }
        var packages: [StoredDeployPackage] = []
        for name in names {
            let folder = root.appendingPathComponent(name, isDirectory: true)
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory),
                  isDirectory.boolValue,
                  let stored = loadStoredPackage(folderURL: folder) else {
                continue
            }
            packages.append(stored)
        }
        return packages.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }

    static func loadStoredPackage(folderURL: URL) -> StoredDeployPackage? {
        switch loadPackage(from: folderURL) {
        case .failure:
            return nil
        case .success(let loaded):
            let files = loaded.files.map {
                StoredDeployPackageFile(
                    payloadName: normalizePackagePath($0.source),
                    destinationPath: $0.relativePath,
                    size: $0.data.count
                )
            }
            return StoredDeployPackage(
                id: folderURL.lastPathComponent,
                folderURL: folderURL,
                name: loaded.name,
                bundleID: loaded.bundleID,
                scope: loaded.scope,
                files: files
            )
        }
    }

    // MARK: Drafts & payloads

    static func makeNewStoredPackage() -> StoredDeployPackage? {
        guard let root = packageStoreRootURL() else { return nil }
        let id = UUID().uuidString
        let folder = root.appendingPathComponent(id, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        } catch {
            print("[Deploy] could not create the package folder \(folder.path): \(error)")
            return nil
        }
        print("[Deploy] new package draft created: \(id)")
        return StoredDeployPackage(
            id: id, folderURL: folder,
            name: nil, bundleID: "", scope: "Application", files: []
        )
    }

    static func addPayload(to folderURL: URL, from sourceURL: URL, takenNames: Set<String>) -> (name: String, size: Int)? {
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: sourceURL) else {
            print("[Deploy] payload pick could not be read: \(sourceURL.path)")
            return nil
        }
        let candidate = uniquePayloadName(for: sourceURL.lastPathComponent, takenNames: takenNames, folderURL: folderURL)
        let destination = folderURL.appendingPathComponent(candidate)
        do {
            try data.write(to: destination)
        } catch {
            print("[Deploy] payload copy failed for \(candidate): \(error)")
            return nil
        }
        print("[Deploy] payload added to package \(folderURL.lastPathComponent): \(candidate) (\(data.count) bytes)")
        return (candidate, data.count)
    }

    static func addZipPayloads(to folderURL: URL, from sourceURL: URL, takenNames: Set<String>) -> Result<[(name: String, destination: String, size: Int)], DeployError> {
        let scoped = sourceURL.startAccessingSecurityScopedResource()
        defer { if scoped { sourceURL.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: sourceURL) else {
            return .failure(DeployError(message: "The picked ZIP file could not be read."))
        }
        let entries: [String: Data]
        switch zipEntries(from: data) {
        case .failure(let error): return .failure(error)
        case .success(let dict): entries = dict
        }
        var rows: [(name: String, destination: String, size: Int)] = []
        var written: [URL] = []
        var taken = takenNames
        for (entryPath, entryData) in entries.sorted(by: { $0.key < $1.key }) {
            if entryPath == "manifest.json" { continue }
            if entryPath.hasPrefix("__MACOSX/") { continue }
            if (entryPath as NSString).lastPathComponent == ".DS_Store" { continue }
            guard let destination = cleanRelativePath(entryPath) else { continue }
            let payloadName = uniquePayloadName(for: (entryPath as NSString).lastPathComponent, takenNames: taken, folderURL: folderURL)
            taken.insert(payloadName)
            let destURL = folderURL.appendingPathComponent(payloadName)
            do {
                try entryData.write(to: destURL)
            } catch {
                for url in written { try? FileManager.default.removeItem(at: url) }
                return .failure(DeployError(message: "A file from the ZIP could not be copied into the package: \(error.localizedDescription)"))
            }
            written.append(destURL)
            rows.append((payloadName, destination, entryData.count))
            print("[Deploy] ZIP payload added: \(entryPath) -> \(payloadName) (dest \(destination))")
        }
        guard !rows.isEmpty else {
            return .failure(DeployError(message: "The ZIP holds no files that can be added as payloads."))
        }
        return .success(rows)
    }

    static func removePayload(from folderURL: URL, payloadName: String) {
        let url = folderURL.appendingPathComponent(payloadName)
        do {
            try FileManager.default.removeItem(at: url)
            print("[Deploy] payload removed from package \(folderURL.lastPathComponent): \(payloadName)")
        } catch {
            print("[Deploy] payload remove failed for \(payloadName): \(error)")
        }
    }

    private static func uniquePayloadName(for original: String, takenNames: Set<String>, folderURL: URL?) -> String {
        let ns = original as NSString
        let base = ns.deletingPathExtension
        let ext = ns.pathExtension
        var candidate = original
        var counter = 2
        while takenNames.contains(candidate)
                || (folderURL.map { FileManager.default.fileExists(atPath: $0.appendingPathComponent(candidate).path) } ?? false) {
            candidate = ext.isEmpty ? "\(base)-\(counter)" : "\(base)-\(counter).\(ext)"
            counter += 1
        }
        return candidate
    }

    // MARK: Saving

    static func saveStoredPackage(_ package: StoredDeployPackage) -> Result<StoredDeployPackage, DeployError> {
        do {
            try FileManager.default.createDirectory(at: package.folderURL, withIntermediateDirectories: true)
        } catch {
            return .failure(DeployError(message: "The package folder could not be created: \(error.localizedDescription)"))
        }

        var manifest: [String: Any] = [
            "bundleID": package.bundleID.trimmingCharacters(in: .whitespacesAndNewlines),
            "scope": package.scope,
            "files": package.files.map { ["path": $0.destinationPath, "source": $0.payloadName] },
        ]
        if let name = package.name?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            manifest["name"] = name
        }
        guard let manifestData = try? JSONSerialization.data(withJSONObject: manifest, options: [.prettyPrinted, .sortedKeys]) else {
            return .failure(DeployError(message: "The manifest could not be encoded."))
        }

        var entries: [String: Data] = ["manifest.json": manifestData]
        for file in package.files {
            let payloadURL = package.folderURL.appendingPathComponent(file.payloadName)
            guard let data = try? Data(contentsOf: payloadURL) else {
                return .failure(DeployError(message: "The payload file \"\(file.payloadName)\" could not be read from the package folder."))
            }
            entries[normalizePackagePath(file.payloadName)] = data
        }

        // The loader's own validation is the gate.
        switch buildPackage(entries: entries) {
        case .failure(let error):
            print("[Deploy] package save rejected: \(error.message)")
            return .failure(error)
        case .success:
            break
        }

        do {
            try manifestData.write(to: package.folderURL.appendingPathComponent("manifest.json"))
        } catch {
            return .failure(DeployError(message: "The manifest could not be written: \(error.localizedDescription)"))
        }
        print("[Deploy] package saved: \(package.displayName) — \(package.bundleID), scope \(package.scope), \(package.files.count) file(s)")
        guard let stored = loadStoredPackage(folderURL: package.folderURL) else {
            return .failure(DeployError(message: "The package was written but could not be reloaded."))
        }
        return .success(stored)
    }

    // MARK: Import & delete

    static func importIntoStore(from url: URL) -> Result<StoredDeployPackage, DeployError> {
        let loaded: LoadedDeployPackage
        switch loadPackage(from: url) {
        case .failure(let error):
            return .failure(error)
        case .success(let package):
            loaded = package
        }
        guard let draft = makeNewStoredPackage() else {
            return .failure(DeployError(message: "The package store is unavailable (the App Group container did not resolve)."))
        }
        var taken = Set<String>()
        var files: [StoredDeployPackageFile] = []
        for file in loaded.files {
            let original = (normalizePackagePath(file.source) as NSString).lastPathComponent
            let candidate = uniquePayloadName(for: original, takenNames: taken, folderURL: nil)
            taken.insert(candidate)
            do {
                try file.data.write(to: draft.folderURL.appendingPathComponent(candidate))
            } catch {
                deleteStoredPackage(draft)
                return .failure(DeployError(message: "A payload file could not be copied into the store: \(error.localizedDescription)"))
            }
            files.append(StoredDeployPackageFile(payloadName: candidate, destinationPath: file.relativePath, size: file.data.count))
        }
        var stored = draft
        stored.name = loaded.name
        stored.bundleID = loaded.bundleID
        stored.scope = loaded.scope
        stored.files = files
        switch saveStoredPackage(stored) {
        case .failure(let error):
            deleteStoredPackage(draft)
            return .failure(error)
        case .success(let saved):
            print("[Deploy] package imported into the store: \(saved.displayName) (\(saved.id))")
            return .success(saved)
        }
    }

    @discardableResult
    static func deleteStoredPackage(_ package: StoredDeployPackage) -> Bool {
        guard let root = packageStoreRootURL() else { return false }
        let folder = package.folderURL.standardizedFileURL
        guard folder.deletingLastPathComponent().path == root.standardizedFileURL.path else {
            print("[Deploy] delete refused — \(folder.path) is not inside the package store")
            return false
        }
        do {
            try FileManager.default.removeItem(at: folder)
            print("[Deploy] package deleted: \(package.displayName) (\(package.id))")
            return true
        } catch {
            print("[Deploy] package delete failed for \(folder.path): \(error)")
            return false
        }
    }

    // MARK: Export

    static func exportZipURL(for package: StoredDeployPackage) -> URL? {
        var entries: [(name: String, data: Data)] = []
        let manifestURL = package.folderURL.appendingPathComponent("manifest.json")
        guard let manifestData = try? Data(contentsOf: manifestURL) else {
            print("[Deploy] export refused — \(package.folderURL.path) has no readable manifest.json")
            return nil
        }
        entries.append(("manifest.json", manifestData))
        for file in package.files {
            let payloadURL = package.folderURL.appendingPathComponent(file.payloadName)
            guard let data = try? Data(contentsOf: payloadURL) else {
                print("[Deploy] export refused — payload \(file.payloadName) could not be read")
                return nil
            }
            entries.append((file.payloadName, data))
        }

        let base = String(package.displayName.unicodeScalars.map { scalar -> Character in
            if CharacterSet.alphanumerics.contains(scalar) || scalar == " " || scalar == "-" || scalar == "_" || scalar == "." {
                return Character(scalar)
            }
            return "-"
        }).trimmingCharacters(in: .whitespaces)
        let fileName = (base.isEmpty ? "DeployPackage" : base) + ".zip"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        do {
            try makeStoredZip(entries: entries).write(to: url)
        } catch {
            print("[Deploy] export write failed: \(error)")
            return nil
        }
        print("[Deploy] package exported: \(url.path) (\(entries.count) entries)")
        return url
    }

    // MARK: Minimal ZIP writer (stored entries)

    static func makeStoredZip(entries: [(name: String, data: Data)]) -> Data {
        func le16(_ value: UInt16) -> Data {
            var v = value.littleEndian
            return Data(bytes: &v, count: 2)
        }
        func le32(_ value: UInt32) -> Data {
            var v = value.littleEndian
            return Data(bytes: &v, count: 4)
        }
        let components = Calendar(identifier: .gregorian).dateComponents(
            [.year, .month, .day, .hour, .minute, .second], from: Date()
        )
        let dosTime = UInt16(((components.hour ?? 0) << 11) | ((components.minute ?? 0) << 5) | ((components.second ?? 0) / 2))
        let dosDate = UInt16((((components.year ?? 1980) - 1980) << 9) | ((components.month ?? 1) << 5) | (components.day ?? 1))

        var out = Data()
        var central = Data()
        for entry in entries {
            let nameBytes = [UInt8](entry.name.utf8)
            let crc = crc32(entry.data)
            let size = UInt32(entry.data.count)
            let localOffset = UInt32(out.count)

            out += le32(0x0403_4B50)              // local file header
            out += le16(20)                       // version needed
            out += le16(0x0800)                   // flag: UTF-8 names
            out += le16(0)                        // method: stored
            out += le16(dosTime)
            out += le16(dosDate)
            out += le32(crc)
            out += le32(size)                     // compressed size
            out += le32(size)                     // uncompressed size
            out += le16(UInt16(nameBytes.count))
            out += le16(0)                        // extra length
            out += Data(nameBytes)
            out += entry.data

            central += le32(0x0201_4B50)          // central directory
            central += le16(20)                   // version made by
            central += le16(20)                   // version needed
            central += le16(0x0800)
            central += le16(0)
            central += le16(dosTime)
            central += le16(dosDate)
            central += le32(crc)
            central += le32(size)
            central += le32(size)
            central += le16(UInt16(nameBytes.count))
            central += le16(0)                    // extra length
            central += le16(0)                    // comment length
            central += le16(0)                    // disk number
            central += le16(0)                    // internal attributes
            central += le32(0)                    // external attributes
            central += le32(localOffset)
            central += Data(nameBytes)
        }
        let cdOffset = UInt32(out.count)
        out += central
        out += le32(0x0605_4B50)                  // end of central directory
        out += le16(0)                            // disk number
        out += le16(0)                            // CD start disk
        out += le16(UInt16(entries.count))        // entries on this disk
        out += le16(UInt16(entries.count))        // total entries
        out += le32(UInt32(central.count))
        out += le32(cdOffset)
        out += le16(0)                            // comment length
        return out
    }

    private static func crc32(_ data: Data) -> UInt32 {
        let table: [UInt32] = (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB8_8320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
        var crc: UInt32 = 0xFFFF_FFFF
        for byte in data {
            crc = (crc >> 8) ^ table[Int((crc ^ UInt32(byte)) & 0xFF)]
        }
        return crc ^ 0xFFFF_FFFF
    }
}
