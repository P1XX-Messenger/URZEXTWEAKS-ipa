
import Foundation
import WorkTweaksBackupFFI

enum WTRustLog {
    private static var installed = false
    private static let lock = NSLock()

    /// Install the Rust library's global log subscriber (idempotent).
    /// Safe to call on every launch; later calls are no-ops.
    static func install() {
        var shouldInstall = false
        lock.withLock {
            if !installed {
                installed = true
                shouldInstall = true
            }
        }
        guard shouldInstall else { return }

        // Non-capturing closure → C function pointer (ALLogCallback).
        let callback: ALLogCallback = { _, msg in
            guard let msg else { return }
            print("[Rust] \(String(cString: msg))")
        }
        let rc = wtb_log_init(callback, nil)
        if rc != 0 {
            print("[Rust] wtb_log_init returned \(rc) (1 = already initialised)")
        }
    }
}
