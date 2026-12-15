import Foundation
import Darwin

// MARK: - Container support (Gestalt-Tweak fork primitives)
//    (SandboxBridge.swift), the direct port of the fork's

func wtPathleakChildren(_ root: String) -> [String]? {
    let files = FileManager.default
    let baselineURL = files.temporaryDirectory.appendingPathComponent(".baseline_\(UUID().uuidString)")
    var baselineInode: UInt64 = 0
    do {
        try "helloworld".write(to: baselineURL, atomically: true, encoding: .utf8)
        var baselineInfo = stat()
        if stat(baselineURL.path, &baselineInfo) == 0 {
            baselineInode = baselineInfo.st_ino
            print("(containers) baseline: \(baselineInode)")
        }
        try files.removeItem(at: baselineURL)
    } catch {
        print("(containers) failed to get baseline inode: \(error)")
    }
    guard baselineInode > 0 else { return nil }

    let scanRoot = canonicalScanPath(root)
    if scanRoot != root {
        print("(containers) canonicalized scan root: \(root) -> \(scanRoot)")
    }

    print("(containers) pathleak scan of \(scanRoot) up to inode \(baselineInode) — this can take a while…")
    let started = Date()
    let found = pathleak(scanRoot, baselineInode) ?? []
    let elapsed = Date().timeIntervalSince(started)
    print(String(format: "(containers) pathleak found %d container(s) under %@ in %.1fs.", found.count, scanRoot, elapsed))
    return found.sorted()
}

func wtContainerIdentifier(atPath path: String) -> String? {
    let handle = consumeExtension(path)
    guard handle > 0 else { return nil }
    defer { releaseExtension(handle) }

    var buf = [CChar](repeating: 0, count: 512)
    let len = getxattr(path, "com.apple.containermanager.identifier", &buf, 511, 0, 0)
    if len > 0 { return String(cString: buf) }

    for name in [".com.apple.mobile_container_manager.metadata.plist",
                 "com.apple.mobile_container_manager.metadata.plist"] {
        let url = URL(fileURLWithPath: (path as NSString).appendingPathComponent(name))
        guard let data = try? Data(contentsOf: url),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any],
              let identifier = plist["MCMMetadataIdentifier"] as? String else {
            continue
        }
        print("[containers] \(path) identifier via metadata plist: \(identifier)")
        return identifier
    }
    return nil
}

/// Human-friendly byte size for container/file rows.
func wtFormatSize(_ bytes: Int64) -> String {
    ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
}

