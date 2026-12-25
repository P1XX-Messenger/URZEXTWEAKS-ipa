import Foundation
import Combine

// MARK: - Shared writer for the .GlobalPreferences extras (v9.0 – v11.0)

/// Opens a preferences plist through the sandbox escape, edits it in memory
/// and writes it back with a readback check — the same route the Liquid Glass
/// page uses. One grant per write.
enum WTGlobalPrefsIO {
    static let prefsDir = "/private/var/mobile/Library/Preferences"
    static let globalPrefsPath = prefsDir + "/.GlobalPreferences.plist"
    static let accessibilityPath = prefsDir + "/com.apple.Accessibility.plist"

    static func readDict(atPath path: String) -> NSMutableDictionary? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [.mutableContainersAndLeaves], format: nil)
        return plist as? NSMutableDictionary
    }

    static func boolValue(_ raw: Any?) -> Bool? {
        if let flag = raw as? Bool { return flag }
        if let number = raw as? NSNumber { return number.boolValue }
        return nil
    }

    /// Grants access to `path`, runs `edit` on its plist and writes the file
    /// back. Returns nil on success, or the reason it failed.
    static func update(path: String, edit: (NSMutableDictionary) -> Void) -> String? {
        let handle = consumeExtension(path)
        guard handle > 0 else {
            return "The sandbox escape could not open the preferences file."
        }
        defer { releaseExtension(handle) }
        guard let dict = readDict(atPath: path) else {
            return "The preferences file could not be read."
        }
        edit(dict)
        guard let data = try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0) else {
            return "The preferences could not be serialized."
        }
        do {
            try data.write(to: URL(fileURLWithPath: path), options: [])
        } catch {
            print("[WTExtras] write failed for \(path): \(error)")
            return "The preference file could not be written."
        }
        guard let readback = try? Data(contentsOf: URL(fileURLWithPath: path)), readback == data else {
            return "The write could not be verified."
        }
        return nil
    }

    /// Reads a plist while a grant on its folder or file is already held.
    static func readWithGrant(path: String) -> NSMutableDictionary? {
        readDict(atPath: path)
    }
}

// MARK: - Animation Speed (v9.0.1 / v10.0)

/// Speeds up app open and close animations with UIKit's global animation drag
/// coefficient, and can switch Reduce Motion on. Both live in preference
/// files the sandbox escape can reach; a respring applies them.
final class AnimationSpeedManager: ObservableObject {
    static let shared = AnimationSpeedManager()

    static let speedKey = "UIAnimationDragCoefficient"
    static let reduceMotionKey = "ReduceMotionEnabled"

    struct Speed: Identifiable {
        let id: String
        let title: String
        let detail: String
        /// The value written into UIAnimationDragCoefficient.
        let coefficient: Double
    }

    static let speeds: [Speed] = [
        Speed(id: "normal", title: "Normal", detail: "The standard iOS animation speed.", coefficient: 1.0),
        Speed(id: "fast", title: "Faster (2×)", detail: "App open and close animations run twice as fast.", coefficient: 2.0),
        Speed(id: "fast4", title: "Very fast (4×)", detail: "Animations run four times as fast.", coefficient: 4.0),
        Speed(id: "instant", title: "Almost instant (10×)", detail: "Animations are nearly instant.", coefficient: 10.0),
    ]

    @Published var selectedSpeed = "normal"
    @Published var reduceMotion = false
    @Published var isReady = false
    @Published var note = ""

    private init() {}

    func load() {
        isReady = false
        let handle = consumeExtension(WTGlobalPrefsIO.globalPrefsPath)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences file."
            return
        }
        defer { releaseExtension(handle) }
        guard let global = WTGlobalPrefsIO.readWithGrant(path: WTGlobalPrefsIO.globalPrefsPath) else {
            note = "The global preferences file could not be read."
            return
        }
        let coefficient = (global.object(forKey: Self.speedKey) as? NSNumber)?.doubleValue ?? 1.0
        selectedSpeed = Self.speeds.min { abs($0.coefficient - coefficient) < abs($1.coefficient - coefficient) }?.id ?? "normal"

        let accHandle = consumeExtension(WTGlobalPrefsIO.accessibilityPath)
        if accHandle > 0 {
            defer { releaseExtension(accHandle) }
            if let acc = WTGlobalPrefsIO.readWithGrant(path: WTGlobalPrefsIO.accessibilityPath) {
                reduceMotion = WTGlobalPrefsIO.boolValue(acc.object(forKey: Self.reduceMotionKey)) == true
            }
        }
        isReady = true
        note = "Ready."
    }

    func setSpeed(_ id: String) {
        selectedSpeed = id
    }

    /// Writes the chosen speed and the Reduce Motion switch. Returns nil on
    /// success, or the reason it failed.
    @discardableResult
    func apply(speedID: String, reduceMotion: Bool) -> String? {
        let speed = Self.speeds.first { $0.id == speedID } ?? Self.speeds[0]
        if let error = WTGlobalPrefsIO.update(path: WTGlobalPrefsIO.accessibilityPath, edit: { dict in
            dict[Self.reduceMotionKey] = reduceMotion
        }) {
            note = error
            return error
        }
        if let error = WTGlobalPrefsIO.update(path: WTGlobalPrefsIO.globalPrefsPath, edit: { dict in
            if speed.coefficient == 1.0 {
                dict.removeObject(forKey: Self.speedKey)
            } else {
                dict[Self.speedKey] = speed.coefficient
            }
        }) {
            note = error
            return error
        }
        selectedSpeed = speed.id
        self.reduceMotion = reduceMotion
        isReady = true
        note = "Saved — respring to apply."
        return nil
    }
}

// MARK: - SpringBoard & Status Bar flags (v9.0)

/// SpringBoard reads these switches from the global preferences file, the
/// same way the Liquid Glass keys work. Each toggle writes `true` while on
/// and removes the key while off; a respring applies the change.
final class SpringBoardPrefsManager: ObservableObject {
    static let shared = SpringBoardPrefsManager()

    struct Item: Identifiable {
        let id: String
        let title: String
        let detail: String
    }

    static let items: [Item] = [
        Item(id: "UIStatusBarShowBuildVersion", title: "Show Build in Status Bar", detail: "Shows the iOS build number in the status bar where it fits."),
        Item(id: "SBShowRSSI", title: "Numeric Signal Strength", detail: "Shows the cellular signal as a number where the status bar layout supports it."),
        Item(id: "SBNeverBreadcrumb", title: "Hide Back Breadcrumb", detail: "Hides the “back to app” link in the status bar."),
        Item(id: "SBHideLowPowerAlerts", title: "Hide Low-Battery Alerts", detail: "No 20% and 10% battery pop-ups."),
        Item(id: "SBDontLockAfterCrash", title: "Skip Lock After Respring", detail: "Goes straight to the Home Screen after a respring."),
        Item(id: "SBDisableParallax", title: "Disable Home Screen Parallax", detail: "Stops the wallpaper tilting with the gyroscope."),
        Item(id: "SBDisableIconFlyInAnimation", title: "Disable Unlock Icon Fly-In", detail: "Skips the icon fly-in animation when unlocking."),
        Item(id: "SBDisableClockIconSecondsHand", title: "Freeze Clock Icon Second Hand", detail: "Stops the Home Screen Clock icon redrawing its second hand."),
        Item(id: "MetalForceHudEnabled", title: "Metal Performance HUD", detail: "Shows FPS and GPU memory on Metal apps with a development signature."),
        Item(id: "AccessoryDeveloperEnabled", title: "Accessory Developer Mode", detail: "Turns on the accessory developer settings."),
    ]

    @Published var states: [String: Bool] = [:]
    @Published var isReady = false
    @Published var dirty = false
    @Published var note = ""

    private var dict: NSMutableDictionary?

    private init() {}

    func load() {
        isReady = false
        let handle = consumeExtension(WTGlobalPrefsIO.globalPrefsPath)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences file."
            return
        }
        defer { releaseExtension(handle) }
        guard let plist = WTGlobalPrefsIO.readWithGrant(path: WTGlobalPrefsIO.globalPrefsPath) else {
            note = "The global preferences file could not be read."
            return
        }
        dict = plist
        var loaded: [String: Bool] = [:]
        for item in Self.items {
            loaded[item.id] = WTGlobalPrefsIO.boolValue(plist.object(forKey: item.id)) == true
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
            dict[item.id] = true
        } else {
            dict.removeObject(forKey: item.id)
        }
    }

    /// Writes the file back. Returns nil on success, or the reason it failed.
    @discardableResult
    func apply() -> String? {
        guard let dict else { return "Nothing is loaded." }
        let handle = consumeExtension(WTGlobalPrefsIO.globalPrefsPath)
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
            try data.write(to: URL(fileURLWithPath: WTGlobalPrefsIO.globalPrefsPath), options: [])
        } catch {
            print("[WTExtras] write failed: \(error)")
            note = "The preference file could not be written."
            return note
        }
        guard let readback = try? Data(contentsOf: URL(fileURLWithPath: WTGlobalPrefsIO.globalPrefsPath)), readback == data else {
            note = "The write could not be verified."
            return note
        }
        dirty = false
        note = "Saved — respring to apply."
        return nil
    }
}
