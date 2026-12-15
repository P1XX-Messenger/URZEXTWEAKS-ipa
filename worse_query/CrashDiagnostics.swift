import Foundation
import Combine
import Darwin

// MARK: - Jetsam & crash diagnostics

enum CrashKind: String {
    case jetsam = "Jetsam"
    case crash = "Crash"
    case panic = "Panic"
    case generic = "System Event"

    var systemImage: String {
        switch self {
        case .jetsam: return "xmark.octagon.fill"
        case .crash: return "exclamationmark.triangle.fill"
        case .panic: return "bolt.fill"
        case .generic: return "doc.fill"
        }
    }
}

struct CrashReport: Identifiable {
    let id: String
    let path: String
    let fileName: String
    let date: Date
    let size: Int64
    let bugType: String
    let kind: CrashKind
    /// App or process name from the .ips header.
    let title: String
    let subtitle: String
    /// Names of the processes Jetsam killed (first 3).
    let killedNames: [String]
    /// Crash detail: procName / exception / signal / indicator.
    let exceptionDetail: String?
}

final class CrashDiagnostics: ObservableObject {
    static let systemGroupParent = "/private/var/containers/Shared/SystemGroup"
    static let osanalyticsGroupID = "systemgroup.com.apple.osanalytics"
    static let diagRelativeLayouts = ["DiagnosticsReports", "DiagnosticReports", "Library/Logs/DiagnosticReports"]

    static let diagRoots: [String] = [
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.osanalytics/DiagnosticsReports",
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.osanalytics/DiagnosticReports",
        "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.osanalytics/Library/Logs/DiagnosticReports",
        "/private/var/mobile/Library/Logs/CrashReporter/DiagnosticLogs",
        "/private/var/mobile/Library/Logs/CrashReporter",
    ]
    /// The SystemGroup root (first candidate), kept for callers
    /// that only need the canonical location.
    static let diagRoot = diagRoots[0]
    static let retiredSubdir = "Retired"

    enum LoadState {
        case idle
        case loading
        case ready
        case blocked(String)
    }

    @Published var state: LoadState = .idle
    @Published var reports: [CrashReport] = []
    @Published var canWrite = false
    @Published var isLoading = false
    @Published var isCleaning = false
    @Published var lastResult: String?

    private var resolvedRoot: String?

    private var discoveredRoot: String?
    private var didAttemptPathleakDiscovery = false
    private var discoveryNote = ""

    private var operationRoot: String { resolvedRoot ?? Self.diagRoot }

    // MARK: Load

    func load() {
        guard !isLoading else { return }
        isLoading = true
        state = .loading
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            self.performLoad()
            DispatchQueue.main.async { self.isLoading = false }
        }
    }

    private func performLoad() {
        if discoveredRoot == nil {
            let found = Self.discoverDiagRoot(pathleakAllowed: !didAttemptPathleakDiscovery)
            discoveredRoot = found.root
            if found.didPathleak { didAttemptPathleakDiscovery = true }
            discoveryNote = found.note
            if discoveredRoot == nil {
                print("[Jetsam] discovery found no crash-report store — static candidates only")
            }
        }
        let candidates = (discoveredRoot.map { [$0] } ?? []) + Self.diagRoots.filter { $0 != discoveredRoot }

        var lastCode: Int64 = -1
        var discoveredCode: Int64?
        var tried: [String] = []
        var resolved: (root: String, handle: Int64)?
        for root in candidates {
            let handle = consumeExtension(root)
            print("[Jetsam] grant for \(root) -> \(handle)")
            tried.append("\(root) (code \(handle))")
            if root == discoveredRoot { discoveredCode = handle }
            if handle <= 0 {
                lastCode = handle
                continue
            }
            resolved = (root, handle)
            print("[Jetsam] resolved \(root)")
            break
        }
        guard let resolved else {
            let cause: String
            if let discovered = discoveredRoot, let code = discoveredCode {
                cause = "Discovery found the crash-report store at \(discovered), but its grant was refused (code \(code))."
            } else {
                cause = "The crash-report store could not be found. \(discoveryNote)"
            }
            finishBlocked("\(cause) Tried: \(tried.joined(separator: "; ")). Last grant code \(lastCode). Nothing was read or written — the exact grant results are in the Log.")
            return
        }
        defer { releaseExtension(resolved.handle) }
        self.resolvedRoot = resolved.root

        let fm = FileManager.default
        guard fm.fileExists(atPath: resolved.root) else {
            finishBlocked("DiagnosticReports was not found at \(resolved.root). Nothing was read or written.")
            return
        }
        let writable = fm.isWritableFile(atPath: resolved.root)
        print("[Jetsam] \(resolved.root) writable: \(writable)")

        var found: [CrashReport] = []
        for dir in [resolved.root, (resolved.root as NSString).appendingPathComponent(Self.retiredSubdir)] {
            guard let children = try? fm.contentsOfDirectory(atPath: dir) else { continue }
            for child in children {
                let full = (dir as NSString).appendingPathComponent(child)
                guard Self.isReportFile(name: child, path: full) else { continue }
                guard let attrs = try? fm.attributesOfItem(atPath: full),
                      let size = attrs[.size] as? Int64,
                      let date = attrs[.modificationDate] as? Date else { continue }
                if let report = Self.parseReport(at: full, fileName: child, date: date, size: size) {
                    found.append(report)
                }
            }
        }
        found.sort { $0.date > $1.date }
        print("[Jetsam] \(found.count) report(s) listed")
        DispatchQueue.main.async {
            self.reports = found
            self.canWrite = writable
            self.state = .ready
        }
    }

    private func finishBlocked(_ message: String) {
        print("[Jetsam] blocked: \(message)")
        DispatchQueue.main.async {
            self.state = .blocked(message)
        }
    }

    // MARK: Discovery

    private static func discoverDiagRoot(pathleakAllowed: Bool) -> (root: String?, note: String, didPathleak: Bool) {
        let fm = FileManager.default

        let parentHandle = consumeExtension(systemGroupParent)
        print("[Jetsam] discovery: parentdir grant for \(systemGroupParent) -> \(parentHandle)")
        if parentHandle > 0 {
            defer { releaseExtension(parentHandle) }
            guard let children = try? fm.contentsOfDirectory(atPath: systemGroupParent) else {
                print("[Jetsam] discovery: parent granted but its listing failed")
                return (nil, "SystemGroup parent granted (code \(parentHandle)) but its listing failed.", false)
            }
            print("[Jetsam] discovery: \(children.count) SystemGroup child(ren) listed")
            let found = Self.matchDiagRoot(children: children, underGrant: true)
            if found.root != nil {
                return (found.root, found.note, false)
            }
            return (nil, "SystemGroup parent granted (code \(parentHandle)); \(children.count) child(ren) listed, none is the osanalytics store.", false)
        }

        guard pathleakAllowed else {
            print("[Jetsam] discovery: parentdir grant refused (\(parentHandle)); pathleak fallback already tried once — not retrying")
            return (nil, "SystemGroup parent grant refused (code \(parentHandle)); pathleak fallback already tried once.", false)
        }
        print("[Jetsam] discovery: parentdir grant refused (\(parentHandle)) — falling back to pathleak scan of \(systemGroupParent) (slow, like the App Data scan)")
        guard let children = wtPathleakChildren(systemGroupParent) else {
            print("[Jetsam] discovery: pathleak scan failed")
            return (nil, "SystemGroup parent grant refused (code \(parentHandle)) and the pathleak scan failed.", true)
        }
        print("[Jetsam] discovery: pathleak found \(children.count) SystemGroup child(ren)")
        let found = Self.matchDiagRoot(children: children, underGrant: false)
        if found.root != nil {
            return (found.root, found.note, true)
        }
        return (nil, "SystemGroup parent grant refused (code \(parentHandle)); pathleak listed \(children.count) child(ren), none is the osanalytics store.", true)
    }

    private static func matchDiagRoot(children: [String], underGrant: Bool) -> (root: String?, note: String) {
        // Normalise to full paths.
        let full = children.map { child -> String in
            child.hasPrefix("/") ? child : (systemGroupParent as NSString).appendingPathComponent(child)
        }.filter { !(($0 as NSString).lastPathComponent).hasPrefix(".") }

        // Pass 1: the osanalytics group, by name or identifier.
        for child in full {
            let name = (child as NSString).lastPathComponent
            var isGroup = (name == osanalyticsGroupID)
            if !isGroup, underGrant {
                // Free under the parent grant: no per-child
                // grant needed to read the xattr.
                var buf = [CChar](repeating: 0, count: 512)
                let len = getxattr(child, "com.apple.containermanager.identifier", &buf, 511, 0, 0)
                if len > 0, String(cString: buf) == osanalyticsGroupID {
                    isGroup = true
                }
            }
            if !isGroup { continue }
            if underGrant {
                if let store = Self.storeLayout(inGroupRoot: child) {
                    print("[Jetsam] discovery: osanalytics group at \(child), store at \(store)")
                    return (store, "osanalytics group found at \(child).")
                }
                print("[Jetsam] discovery: osanalytics group found at \(child) but it holds no DiagnosticsReports layout")
                return (nil, "osanalytics group found at \(child), but it holds no DiagnosticsReports folder on this iOS.")
            }
            // Pathleak mode: grant the group dir itself, then
            // probe its layouts under that grant.
            let handle = consumeExtension(child)
            guard handle > 0 else { continue }
            defer { releaseExtension(handle) }
            if let store = Self.storeLayout(inGroupRoot: child) {
                print("[Jetsam] discovery: osanalytics group at \(child), store at \(store) (via pathleak)")
                return (store, "osanalytics group found at \(child).")
            }
            print("[Jetsam] discovery: osanalytics group found at \(child) but it holds no DiagnosticsReports layout")
            return (nil, "osanalytics group found at \(child), but it holds no DiagnosticsReports folder on this iOS.")
        }

        // Pass 2: any child holding a report-store layout.
        // A layout holding report files wins over an empty one.
        var emptyFallback: String?
        for child in full {
            if underGrant {
                guard let store = Self.storeLayout(inGroupRoot: child) else { continue }
                if Self.containsReportFile(atPath: store) {
                    print("[Jetsam] discovery: report store at \(store) (no identifier match — matched by layout)")
                    return (store, "Report store found at \(store) (matched by its DiagnosticsReports folder).")
                }
                if emptyFallback == nil { emptyFallback = store }
            } else {
                guard let found = Self.grantedStoreLayout(inGroupRoot: child) else { continue }
                if found.hasReports {
                    print("[Jetsam] discovery: report store at \(found.path) (no identifier match — matched by layout, via pathleak)")
                    return (found.path, "Report store found at \(found.path) (matched by its DiagnosticsReports folder).")
                }
                if emptyFallback == nil { emptyFallback = found.path }
            }
        }
        if let emptyFallback {
            print("[Jetsam] discovery: empty report store at \(emptyFallback) (no identifier match — matched by layout)")
            return (emptyFallback, "Report store found at \(emptyFallback) (matched by its DiagnosticsReports folder).")
        }
        return (nil, "No SystemGroup child is the osanalytics store.")
    }

    /// First report-store layout that exists as a directory
    /// under a group root. Runs under the caller's grant.
    private static func storeLayout(inGroupRoot groupRoot: String) -> String? {
        let fm = FileManager.default
        for layout in diagRelativeLayouts {
            let path = (groupRoot as NSString).appendingPathComponent(layout)
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                return path
            }
        }
        return nil
    }

    private static func grantedStoreLayout(inGroupRoot groupRoot: String) -> (path: String, hasReports: Bool)? {
        for layout in diagRelativeLayouts {
            let path = (groupRoot as NSString).appendingPathComponent(layout)
            let handle = consumeExtension(path)
            guard handle > 0 else { continue }
            defer { releaseExtension(handle) }
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: path, isDirectory: &isDir), isDir.boolValue {
                return (path, Self.containsReportFile(atPath: path))
            }
        }
        return nil
    }

    private static func containsReportFile(atPath path: String) -> Bool {
        guard let children = try? FileManager.default.contentsOfDirectory(atPath: path) else { return false }
        return children.contains { $0.contains(".ips") || $0.hasSuffix(".crash") || $0.hasSuffix(".panic") }
    }

    // MARK: Scan

    private static func isReportFile(name: String, path: String) -> Bool {
        guard name.contains(".ips") || name.hasSuffix(".crash") || name.hasSuffix(".panic") else {
            return false
        }
        // Regular files only (lstat check — no symlinks, no dirs).
        var info = stat()
        guard lstat(path, &info) == 0 else { return false }
        return (info.st_mode & S_IFMT) == S_IFREG
    }

    // MARK: Parse

    private static func parseReport(at path: String, fileName: String, date: Date, size: Int64) -> CrashReport? {
        guard let handle = FileHandle(forReadingAtPath: path) else { return nil }
        defer { try? handle.close() }
        let head = (try? handle.read(upToCount: 256 * 1024)) ?? Data()
        guard !head.isEmpty else { return nil }

        var header: [String: Any] = [:]
        var body: [String: Any] = [:]
        if let newline = head.firstIndex(of: 0x0A) {
            let headerData = head[..<newline]
            header = (try? JSONSerialization.jsonObject(with: headerData) as? [String: Any]) ?? [:]
            let bodyData = head[head.index(after: newline)...]
            body = (try? JSONSerialization.jsonObject(with: bodyData) as? [String: Any]) ?? [:]
        } else {
            header = (try? JSONSerialization.jsonObject(with: head) as? [String: Any]) ?? [:]
        }

        let bugType = (header["bug_type"] as? String)
            ?? (header["bug_type"] as? NSNumber).map { "\($0.intValue)" }
            ?? ""
        let appName = (header["app_name"] as? String)
            ?? (header["name"] as? String)
            ?? fileName

        let isJetsam = bugType == "298" || fileName.contains("JetsamEvent")
        let isPanic = bugType == "210" || fileName.contains("panic")
        let isCrash = bugType == "309" || bugType == "109"

        if isJetsam {
            var killed: [String] = []
            if let largest = body["largestProcess"] as? String, !largest.isEmpty {
                killed.append(largest)
            }
            if let processes = body["processes"] as? [[String: Any]] {
                for proc in processes {
                    if let name = proc["name"] as? String, !name.isEmpty, !killed.contains(name) {
                        killed.append(name)
                    }
                    if killed.count >= 3 { break }
                }
            }
            let subtitle = killed.isEmpty
                ? "Jetsam (out of memory) — no killed process named in the report"
                : "Jetsam killed: \(killed.joined(separator: ", "))"
            return CrashReport(id: path, path: path, fileName: fileName, date: date, size: size, bugType: bugType, kind: .jetsam, title: "Jetsam event", subtitle: subtitle, killedNames: killed, exceptionDetail: nil)
        }

        if isCrash {
            let procName = body["procName"] as? String ?? appName
            var detailParts: [String] = []
            if let exception = body["exception"] as? [String: Any] {
                if let type = exception["type"] as? String { detailParts.append("Exception: \(type)") }
                if let signal = exception["signal"] as? String { detailParts.append("Signal: \(signal)") }
            }
            if let termination = body["termination"] as? [String: Any],
               let indicator = termination["indicator"] as? String {
                detailParts.append("Termination: \(indicator)")
            }
            return CrashReport(id: path, path: path, fileName: fileName, date: date, size: size, bugType: bugType, kind: .crash, title: procName, subtitle: "Crash (bug_type \(bugType.isEmpty ? "?" : bugType))", killedNames: [], exceptionDetail: detailParts.isEmpty ? nil : detailParts.joined(separator: "\n"))
        }

        if isPanic {
            return CrashReport(id: path, path: path, fileName: fileName, date: date, size: size, bugType: bugType, kind: .panic, title: appName, subtitle: "System / kernel panic or watchdog", killedNames: [], exceptionDetail: nil)
        }

        return CrashReport(id: path, path: path, fileName: fileName, date: date, size: size, bugType: bugType, kind: .generic, title: appName, subtitle: "System event", killedNames: [], exceptionDetail: nil)
    }

    // MARK: Detail preview + share

    /// First 128 KB of the report as text, for the detail sheet.
    func previewText(for report: CrashReport, completion: @escaping (String) -> Void) {
        // Capture the resolved root before dispatching.
        let root = operationRoot
        DispatchQueue.global(qos: .userInitiated).async {
            let handle = consumeExtension(root)
            guard handle > 0 else {
                DispatchQueue.main.async { completion("Could not open \(report.fileName) (grant refused, code \(handle)).") }
                return
            }
            defer { releaseExtension(handle) }
            guard let fh = FileHandle(forReadingAtPath: report.path),
                  let data = try? fh.read(upToCount: 128 * 1024) else {
                DispatchQueue.main.async { completion("Could not read \(report.fileName).") }
                return
            }
            try? fh.close()
            let text = String(decoding: data, as: UTF8.self)
            DispatchQueue.main.async { completion(text) }
        }
    }

    /// Copy the report into our own temp dir (under a grant) so
    /// the share sheet can export the full file.
    func shareURL(for report: CrashReport, completion: @escaping (URL?) -> Void) {
        // Capture the resolved root before dispatching.
        let root = operationRoot
        DispatchQueue.global(qos: .userInitiated).async {
            let handle = consumeExtension(root)
            guard handle > 0 else {
                print("[Jetsam] share grant refused: \(handle)")
                DispatchQueue.main.async { completion(nil) }
                return
            }
            defer { releaseExtension(handle) }
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent(report.fileName)
            try? FileManager.default.removeItem(at: dest)
            guard (try? FileManager.default.copyItem(atPath: report.path, toPath: dest.path)) != nil else {
                DispatchQueue.main.async { completion(nil) }
                return
            }
            DispatchQueue.main.async { completion(dest) }
        }
    }

    // MARK: Clean All

    func cleanAll(completion: @escaping (String) -> Void) {
        guard !isCleaning, canWrite else {
            completion("Clean All is not available — the directory is read-only.")
            return
        }
        isCleaning = true
        let targets = reports
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else { return }
            // Grant the same root the load resolved — never the
            // dead SystemGroup path when a fallback resolved.
            let root = self.operationRoot
            let handle = consumeExtension(root)
            guard handle > 0 else {
                DispatchQueue.main.async {
                    self.isCleaning = false
                    completion("The sandbox extension was refused (code \(handle)). Nothing was deleted.")
                }
                return
            }
            defer { releaseExtension(handle) }

            var deleted = 0
            var freed: Int64 = 0
            for report in targets {
                do {
                    try FileManager.default.removeItem(atPath: report.path)
                    if !FileManager.default.fileExists(atPath: report.path) {
                        deleted += 1
                        freed += report.size
                    }
                } catch {
                    print("[Jetsam] delete failed for \(report.fileName): \(error)")
                }
            }
            let message = "Deleted \(deleted) report(s), freed \(wtFormatSize(freed)). The folders were kept."
            print("[Jetsam] \(message)")
            DispatchQueue.main.async {
                self.isCleaning = false
                self.lastResult = message
                self.load()
                completion(message)
            }
        }
    }
}
