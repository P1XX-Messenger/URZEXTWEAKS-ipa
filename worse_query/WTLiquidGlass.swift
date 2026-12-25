import Foundation
import Combine

// MARK: - Liquid Glass (the glass flags in the global preferences)

/// The Liquid Glass switches live in the user's global preferences file
/// (`.GlobalPreferences.plist`), not in MobileGestalt. The app opens that
/// file through the sandbox escape, edits the glass keys and writes it
/// back — a respring shows the result.
final class LiquidGlassManager: ObservableObject {
    static let shared = LiquidGlassManager()

    static let prefsPath = "/private/var/mobile/Library/Preferences/.GlobalPreferences.plist"

    struct Item: Identifiable {
        let id: String
        let title: String
        let detail: String
        /// The value written while the switch is on.
        let onValue: Bool
    }

    static let items: [Item] = [
        Item(id: "SolariumForceFallback", title: "Liquid Glass Fallback Material", detail: "iOS 26 only: falls back from Liquid Glass to the classic blur material.", onValue: true),
        Item(id: "SolariumDisableOuterRefraction", title: "Disable Outer Refraction", detail: "Stops the lens-like refraction around Liquid Glass controls.", onValue: true),
        Item(id: "SBDisableSpecularEverywhereUsingLSSAssertion", title: "Disable Specular Motion", detail: "Stops the moving edge highlights on glass surfaces.", onValue: true),
        Item(id: "SolariumAllowHDR", title: "Disable HDR Glass Highlights", detail: "Caps the bright HDR highlights on glass controls.", onValue: false),
        Item(id: "SBDisableGlassDock", title: "Disable Glass Dock", detail: "A flat backdrop for the Home Screen Dock instead of glass.", onValue: true),
        Item(id: "SBDisallowGlassTime", title: "Disable Lock-Screen Clock Glass", detail: "Renders the Lock Screen clock in a solid font.", onValue: true),
        Item(id: "SBDisallowGlassButtons", title: "Disable Lock-Screen Button Glass", detail: "Simplifies the Lock Screen bottom buttons.", onValue: true),
        Item(id: "com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck", title: "Force Liquid Glass on Old Apps", detail: "Makes apps built with older SDKs use the Liquid Glass controls too.", onValue: true),
    ]

    @Published var states: [String: Bool] = [:]
    @Published var isReady = false
    @Published var dirty = false
    @Published var note = ""

    private var dict: NSMutableDictionary?

    private init() {}

    func load() {
        isReady = false
        let handle = consumeExtension(Self.prefsPath)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences file."
            return
        }
        defer { releaseExtension(handle) }
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: Self.prefsPath)),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary else {
            note = "The global preferences file could not be read."
            return
        }
        dict = plist
        var loaded: [String: Bool] = [:]
        for item in Self.items {
            if let flag = plist[item.id] as? Bool {
                loaded[item.id] = flag == item.onValue
            } else if let number = plist[item.id] as? NSNumber {
                loaded[item.id] = number.boolValue == item.onValue
            } else {
                loaded[item.id] = false
            }
        }
        states = loaded
        dirty = false
        isReady = true
        note = "Ready."
    }

    func set(_ item: Item, on: Bool) {
        guard let dict else { return }
        states[item.id] = on
        dirty = true
        if on {
            dict[item.id] = item.onValue
        } else {
            dict.removeObject(forKey: item.id)
        }
    }

    /// Writes the file back. Returns nil on success, or the reason it failed.
    @discardableResult
    func apply() -> String? {
        guard let dict else { return "Nothing is loaded." }
        let handle = consumeExtension(Self.prefsPath)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences file."
            return note
        }
        defer { releaseExtension(handle) }
        guard let data = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
            note = "The preferences could not be serialized."
            return note
        }
        do {
            try data.write(to: URL(fileURLWithPath: Self.prefsPath), options: [])
        } catch {
            print("[LiquidGlass] write failed: \(error)")
            note = "The preference file could not be written."
            return note
        }
        guard let readback = try? Data(contentsOf: URL(fileURLWithPath: Self.prefsPath)), readback == data else {
            note = "The write could not be verified."
            return note
        }
        dirty = false
        note = "Saved — respring to apply."
        return nil
    }
}
