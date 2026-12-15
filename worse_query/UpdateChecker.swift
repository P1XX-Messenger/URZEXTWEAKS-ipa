import Foundation
import Combine

final class UpdateChecker: ObservableObject {
    static let shared = UpdateChecker()

    /// The newer version's number (without the "v"), when one
    /// exists. Nil means up to date, unchecked, or failed.
    @Published private(set) var latestVersion: String?
    /// The release page to open from the notice.
    @Published private(set) var latestReleaseURL: URL?
    /// True once the launch check has finished (success or
    /// failure — the UI never blocks on it).
    @Published private(set) var checked = false

    var updateAvailable: Bool { latestVersion != nil }

    private var didCheck = false

    private var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "8.0"
    }

    func checkIfNeeded() {
        guard !didCheck else { return }
        didCheck = true
        guard let url = URL(string: "https://api.github.com/repos/adnan120hz/WorkTweaks/releases/latest") else { return }
        var request = URLRequest(url: url)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 15
        URLSession.shared.dataTask(with: request) { [weak self] data, _, _ in
            // Any failure (offline, API error, bad JSON) is
            // silent by design: no notice, retry next launch.
            guard let self, let data,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tag = json["tag_name"] as? String,
                  let htmlURL = json["html_url"] as? String else {
                DispatchQueue.main.async { self?.checked = true }
                return
            }
            let latest = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
            guard Self.isNewer(latest, than: self.currentVersion) else {
                print("[Update] up to date — running \(self.currentVersion), latest release is \(latest)")
                DispatchQueue.main.async { self.checked = true }
                return
            }
            print("[Update] newer release available: \(latest) (running \(self.currentVersion))")
            DispatchQueue.main.async {
                self.latestVersion = latest
                self.latestReleaseURL = URL(string: htmlURL)
                self.checked = true
            }
        }.resume()
    }

    /// Semantic comparison of dotted version numbers ("8.0" vs
    /// "7.0", "8.1" vs "8.0.1"). Numeric parts compare
    /// numerically, non-numeric parts as strings, missing parts
    /// count as 0. Equal versions are NOT newer.
    static func isNewer(_ latest: String, than current: String) -> Bool {
        let l = latest.split(separator: ".").map(String.init)
        let c = current.split(separator: ".").map(String.init)
        for i in 0..<max(l.count, c.count) {
            let a = i < l.count ? l[i] : "0"
            let b = i < c.count ? c[i] : "0"
            if let an = Int(a), let bn = Int(b) {
                if an != bn { return an > bn }
            } else if a != b {
                return a > b
            }
        }
        return false
    }
}
