import Foundation
import Combine

// MARK: - Liquid Glass (the glass flags in the global preferences)

/// The Liquid Glass switches live in the user's global preferences file
/// (`.GlobalPreferences.plist`), not in MobileGestalt. The app opens that
/// file through the sandbox escape, edits the glass keys and writes it
/// back — a respring shows the result.
///
/// "Total removal" goes further and writes every layer at once: the
/// global glass flags, the Solarium feature flags in
/// `FeatureFlags/Global.plist` and `FeatureFlags/Domain/SwiftUI.plist`,
/// and Reduce Transparency in `com.apple.Accessibility.plist`, so bars
/// and panels lose their refraction and fall back to solid grey on
/// iOS 26 and iOS 27.
final class LiquidGlassManager: ObservableObject {
    static let shared = LiquidGlassManager()

    static let prefsDir = "/private/var/mobile/Library/Preferences"
    static let prefsPath = prefsDir + "/.GlobalPreferences.plist"
    static let accessibilityPath = prefsDir + "/com.apple.Accessibility.plist"
    static let featureFlagsDir = prefsDir + "/FeatureFlags"
    static let featureFlagsGlobalPath = featureFlagsDir + "/Global.plist"
    static let featureFlagsSwiftUIPath = featureFlagsDir + "/Domain/SwiftUI.plist"

    struct Item: Identifiable {
        let id: String
        let title: String
        let detail: String
        /// The value written while the switch is on.
        let onValue: Bool
    }

    static let items: [Item] = [
        Item(id: "com.apple.SwiftUI.DisableSolarium", title: "Disable Liquid Glass in Apps", detail: "Turns Liquid Glass off in every SwiftUI app's navigation bars, tab bars and controls.", onValue: true),
        Item(id: "SolariumForceFallback", title: "Liquid Glass Fallback Material", detail: "iOS 26 only: falls back from Liquid Glass to the classic blur material.", onValue: true),
        Item(id: "SolariumDisableOuterRefraction", title: "Disable Outer Refraction", detail: "Stops the lens-like refraction around Liquid Glass controls.", onValue: true),
        Item(id: "SBDisableSpecularEverywhereUsingLSSAssertion", title: "Disable Specular Motion", detail: "Stops the moving edge highlights on glass surfaces.", onValue: true),
        Item(id: "SolariumAllowHDR", title: "Disable HDR Glass Highlights", detail: "Caps the bright HDR highlights on glass controls.", onValue: false),
        Item(id: "SBDisableGlassDock", title: "Disable Glass Dock", detail: "A flat backdrop for the Home Screen Dock instead of glass.", onValue: true),
        Item(id: "SBDisallowGlassTime", title: "Disable Lock-Screen Clock Glass", detail: "Renders the Lock Screen clock in a solid font.", onValue: true),
        Item(id: "SBDisallowGlassButtons", title: "Disable Lock-Screen Button Glass", detail: "Simplifies the Lock Screen bottom buttons.", onValue: true),
        Item(id: "com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck", title: "Force Liquid Glass on Old Apps", detail: "Makes apps built with older SDKs use the Liquid Glass controls too.", onValue: true),
    ]

    /// A Solarium-related system feature flag. Wrapped flags are stored as
    /// `{ Enabled = false }`; the plain ones (Photos' Lemonade) as a bool.
    struct FeatureFlag {
        let group: String
        let name: String
        let wrapped: Bool
    }

    /// Flags and values written into `.GlobalPreferences.plist` for total
    /// removal. A `nil` value removes the key (it turns glass on).
    static let totalGlobalKeys: [(key: String, value: Bool?)] = [
        ("com.apple.SwiftUI.DisableSolarium", true),
        ("SolariumForceFallback", true),
        ("SolariumDisableOuterRefraction", true),
        ("SBDisableSpecularEverywhereUsingLSSAssertion", true),
        ("SolariumAllowHDR", false),
        ("SBDisableGlassDock", true),
        ("SBDisallowGlassTime", true),
        ("SBDisallowGlassButtons", true),
        ("com.apple.SwiftUI.IgnoreSolariumLinkedOnCheck", nil),
        ("UIDesignRequiresCompatibility", true),
    ]

    /// The feature flags turned off for total removal — the same set the
    /// app's generated FeatureFlags/Global.plist disables.
    static let featureFlags: [FeatureFlag] = [
        FeatureFlag(group: "AppleMediaServices", name: "Solarium", wrapped: true),
        FeatureFlag(group: "Contacts", name: "avatar_editor_swiftui", wrapped: true),
        FeatureFlag(group: "Contacts", name: "avatar_swiftui", wrapped: true),
        FeatureFlag(group: "Contacts", name: "contact_card_swiftui", wrapped: true),
        FeatureFlag(group: "DocumentCamera", name: "CaptureLiquidGlass", wrapped: true),
        FeatureFlag(group: "IconServices", name: "EnhancedGlass", wrapped: true),
        FeatureFlag(group: "IconServices", name: "SolariumCornerRadius", wrapped: true),
        FeatureFlag(group: "Mail", name: "SolariumSearch", wrapped: true),
        FeatureFlag(group: "Photos", name: "Lemonade", wrapped: false),
        FeatureFlag(group: "Photos", name: "SolariumGridMagicPocket", wrapped: true),
        FeatureFlag(group: "PreferencesFramework", name: "ForcedRetailKioskMode", wrapped: true),
        FeatureFlag(group: "Sharing", name: "ShareSheetSolarium", wrapped: true),
        FeatureFlag(group: "SpringBoard", name: "SolariumElasticHUD", wrapped: true),
        FeatureFlag(group: "SpringBoard", name: "SwiftUITimeAnimation", wrapped: true),
        FeatureFlag(group: "SwiftUI", name: "Solarium", wrapped: true),
    ]

    static let reduceTransparencyKey = "ReduceTransparencyEnabled"

    @Published var states: [String: Bool] = [:]
    @Published var isReady = false
    @Published var dirty = false
    @Published var totalApplied = false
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
        guard let plist = Self.readPlist(atPath: Self.prefsPath) else {
            note = "The global preferences file could not be read."
            return
        }
        dict = plist
        refreshStates(from: plist)
        dirty = false
        note = "Ready."
    }

    private func refreshStates(from plist: NSDictionary) {
        var loaded: [String: Bool] = [:]
        for item in Self.items {
            if let flag = Self.boolValue(plist.object(forKey: item.id)) {
                loaded[item.id] = flag == item.onValue
            } else {
                loaded[item.id] = false
            }
        }
        states = loaded
        totalApplied = Self.boolValue(plist.object(forKey: "com.apple.SwiftUI.DisableSolarium")) == true
        isReady = true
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
        guard let data = Self.serialize(dict) else {
            note = "The preferences could not be serialized."
            return note
        }
        switch Self.write(data, toPath: Self.prefsPath) {
        case .ok:
            break
        case .failed:
            note = "The preference file could not be written."
            return note
        case .unverified:
            note = "The write could not be verified."
            return note
        }
        refreshStates(from: dict)
        dirty = false
        note = "Saved — respring to apply."
        return nil
    }

    // MARK: Total removal

    /// Applies every glass-off setting at once: the global glass flags and
    /// the Solarium feature flags. With `reduceTransparency` it also turns
    /// on Reduce Transparency — note that makes every material, glass or
    /// not, opaque grey. Returns nil on success, or the reason it failed.
    @discardableResult
    func removeGlassEverywhere(reduceTransparency: Bool = false) -> String? {
        let handle = consumeExtension(Self.prefsDir)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences folder."
            return note
        }
        defer { releaseExtension(handle) }

        let fm = FileManager.default
        guard let global = Self.readPlist(atPath: Self.prefsPath) else {
            note = "The global preferences file could not be read."
            return note
        }

        // Only touched when asked for: Reduce Transparency greys every
        // material in iOS, not just the Liquid Glass ones.
        let accessibilityExists = fm.fileExists(atPath: Self.accessibilityPath)
        var accessibility: NSMutableDictionary?
        if reduceTransparency {
            if accessibilityExists {
                guard let existing = Self.readPlist(atPath: Self.accessibilityPath) else {
                    note = "The accessibility preferences file could not be read."
                    return note
                }
                accessibility = existing
            } else {
                accessibility = NSMutableDictionary()
            }
        }

        let ffGlobalExists = fm.fileExists(atPath: Self.featureFlagsGlobalPath)
        let ffGlobal: NSMutableDictionary
        if ffGlobalExists {
            guard let existing = Self.readPlist(atPath: Self.featureFlagsGlobalPath) else {
                note = "The feature flag preferences file could not be read."
                return note
            }
            ffGlobal = existing
        } else {
            ffGlobal = NSMutableDictionary()
        }

        let swiftUIExists = fm.fileExists(atPath: Self.featureFlagsSwiftUIPath)
        let domainSwiftUI: NSMutableDictionary
        if swiftUIExists {
            guard let existing = Self.readPlist(atPath: Self.featureFlagsSwiftUIPath) else {
                note = "The feature flag preferences file could not be read."
                return note
            }
            domainSwiftUI = existing
        } else {
            domainSwiftUI = NSMutableDictionary()
        }

        // Keep the originals once, so Restore puts everything back.
        if !fm.fileExists(atPath: Self.backupURL.path) {
            Self.saveBackup(
                global: global,
                accessibility: accessibility ?? NSDictionary(),
                accessibilityTouched: reduceTransparency,
                featureFlagsGlobalData: ffGlobalExists ? Self.readData(Self.featureFlagsGlobalPath) : nil,
                featureFlagsSwiftUIData: swiftUIExists ? Self.readData(Self.featureFlagsSwiftUIPath) : nil
            )
        }

        for (key, value) in Self.totalGlobalKeys {
            if let value {
                global[key] = value
            } else {
                global.removeObject(forKey: key)
            }
        }
        accessibility?[Self.reduceTransparencyKey] = true

        for flag in Self.featureFlags {
            Self.set(flag, enabled: false, in: ffGlobal)
        }
        if let existing = domainSwiftUI.object(forKey: "Solarium") as? NSMutableDictionary {
            existing["Enabled"] = false
        } else {
            let solarium = NSMutableDictionary()
            solarium["Enabled"] = false
            domainSwiftUI["Solarium"] = solarium
        }

        do {
            try fm.createDirectory(atPath: Self.featureFlagsDir + "/Domain", withIntermediateDirectories: true)
        } catch {
            print("[LiquidGlass] feature flags folder failed: \(error)")
            note = "The feature flags folder could not be created."
            return note
        }

        var accData: Data?
        if let accessibility {
            guard let data = Self.serialize(accessibility) else {
                note = "The preferences could not be serialized."
                return note
            }
            accData = data
        }

        guard let ffGlobalData = Self.serialize(ffGlobal),
              let swiftUIData = Self.serialize(domainSwiftUI),
              let globalData = Self.serialize(global) else {
            note = "The preferences could not be serialized."
            return note
        }

        var writes: [(data: Data, path: String)] = [
            (ffGlobalData, Self.featureFlagsGlobalPath),
            (swiftUIData, Self.featureFlagsSwiftUIPath),
        ]
        if let accData {
            writes.append((accData, Self.accessibilityPath))
        }
        writes.append((globalData, Self.prefsPath))

        for (data, path) in writes {
            switch Self.write(data, toPath: path) {
            case .ok:
                continue
            case .failed:
                note = "The preference file could not be written."
                return note
            case .unverified:
                note = "The write could not be verified."
                return note
            }
        }

        dict = global
        refreshStates(from: global)
        dirty = false
        note = "Saved — respring to apply."
        return nil
    }

    /// Puts the settings from before total removal back (the saved
    /// originals), or removes the overrides when there is no backup.
    @discardableResult
    func restoreGlassEverywhere() -> String? {
        let handle = consumeExtension(Self.prefsDir)
        guard handle > 0 else {
            note = "The sandbox escape could not open the preferences folder."
            return note
        }
        defer { releaseExtension(handle) }

        let fm = FileManager.default
        guard let global = Self.readPlist(atPath: Self.prefsPath) else {
            note = "The global preferences file could not be read."
            return note
        }
        let backup = Self.readBackup()

        var accessibility: NSMutableDictionary?
        if fm.fileExists(atPath: Self.accessibilityPath) {
            guard let existing = Self.readPlist(atPath: Self.accessibilityPath) else {
                note = "The accessibility preferences file could not be read."
                return note
            }
            accessibility = existing
        } else if let backup, (backup["accessibilityTouched"] as? Bool) ?? true {
            accessibility = NSMutableDictionary()
        }
        var accessibilityChanged = false

        if let backup {
            if let savedGlobal = backup["global"] as? [String: Any] {
                for (key, raw) in savedGlobal {
                    if let entry = raw as? [String: Any] {
                        Self.restore(key: key, entry: entry, in: global)
                    }
                }
            }
            let accessibilityTouched = (backup["accessibilityTouched"] as? Bool) ?? true
            if accessibilityTouched,
               let savedAcc = backup["accessibility"] as? [String: Any],
               let entry = savedAcc[Self.reduceTransparencyKey] as? [String: Any] {
                let acc = accessibility ?? NSMutableDictionary()
                Self.restore(key: Self.reduceTransparencyKey, entry: entry, in: acc)
                accessibility = acc
                accessibilityChanged = true
            }
        } else {
            for (key, _) in Self.totalGlobalKeys {
                global.removeObject(forKey: key)
            }
            if let acc = accessibility, acc.object(forKey: Self.reduceTransparencyKey) != nil {
                acc.removeObject(forKey: Self.reduceTransparencyKey)
                accessibilityChanged = true
            }
        }

        guard let globalData = Self.serialize(global) else {
            note = "The preferences could not be serialized."
            return note
        }

        // Feature flag files: the original bytes back from the backup, or
        // removed when there is no backup (the overrides were ours).
        let ffGlobalData: Data?
        let swiftUIData: Data?
        if let backup {
            ffGlobalData = Self.backupFileData(backup["featureFlagsGlobal"])
            swiftUIData = Self.backupFileData(backup["featureFlagsSwiftUI"])
        } else {
            ffGlobalData = nil
            swiftUIData = nil
        }
        for (data, path) in [(ffGlobalData, Self.featureFlagsGlobalPath),
                             (swiftUIData, Self.featureFlagsSwiftUIPath)] {
            if let data {
                switch Self.write(data, toPath: path) {
                case .ok:
                    break
                case .failed:
                    note = "The preference file could not be written."
                    return note
                case .unverified:
                    note = "The write could not be verified."
                    return note
                }
            } else if fm.fileExists(atPath: path) {
                do {
                    try fm.removeItem(atPath: path)
                } catch {
                    print("[LiquidGlass] remove failed for \(path): \(error)")
                    note = "The preference file could not be written."
                    return note
                }
            }
        }

        if accessibilityChanged, let acc = accessibility, let accData = Self.serialize(acc) {
            switch Self.write(accData, toPath: Self.accessibilityPath) {
            case .ok:
                break
            case .failed:
                note = "The preference file could not be written."
                return note
            case .unverified:
                note = "The write could not be verified."
                return note
            }
        }

        switch Self.write(globalData, toPath: Self.prefsPath) {
        case .ok:
            break
        case .failed:
            note = "The preference file could not be written."
            return note
        case .unverified:
            note = "The write could not be verified."
            return note
        }

        dict = global
        refreshStates(from: global)
        dirty = false
        if backup != nil {
            try? fm.removeItem(at: Self.backupURL.path)
        }
        note = "Saved — respring to apply."
        return nil
    }

    // MARK: Backup of the original settings

    private static var backupURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base.appendingPathComponent("LiquidGlassBackup.plist")
    }

    /// Saves the value of every key total removal touches, plus the bytes
    /// of the feature flag files (when they exist), so Restore can undo it.
    private static func saveBackup(global: NSDictionary,
                                   accessibility: NSDictionary,
                                   accessibilityTouched: Bool,
                                   featureFlagsGlobalData: Data?,
                                   featureFlagsSwiftUIData: Data?) {
        func entry(_ raw: Any?) -> [String: Any] {
            if let raw { return ["had": true, "value": raw] }
            return ["had": false]
        }
        func fileEntry(_ data: Data?) -> [String: Any] {
            if let data { return ["had": true, "value": data] }
            return ["had": false]
        }
        var globalSaved: [String: Any] = [:]
        for (key, _) in totalGlobalKeys {
            globalSaved[key] = entry(global.object(forKey: key))
        }
        let backup: [String: Any] = [
            "global": globalSaved,
            "accessibility": [reduceTransparencyKey: entry(accessibility.object(forKey: reduceTransparencyKey))],
            "accessibilityTouched": accessibilityTouched,
            "featureFlagsGlobal": fileEntry(featureFlagsGlobalData),
            "featureFlagsSwiftUI": fileEntry(featureFlagsSwiftUIData),
        ]
        guard let data = try? PropertyListSerialization.data(fromPropertyList: backup, format: .binary, options: 0) else {
            print("[LiquidGlass] backup serialization failed")
            return
        }
        do {
            try data.write(to: backupURL, options: [])
            print("[LiquidGlass] original settings backed up")
        } catch {
            print("[LiquidGlass] backup write failed: \(error)")
        }
    }

    private static func readBackup() -> [String: Any]? {
        guard let data = try? Data(contentsOf: backupURL),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        return plist
    }

    private static func restore(key: String, entry: [String: Any], in dict: NSMutableDictionary) {
        if (entry["had"] as? Bool) == true, let value = entry["value"] {
            dict[key] = value
        } else {
            dict.removeObject(forKey: key)
        }
    }

    private static func backupFileData(_ raw: Any?) -> Data? {
        guard let entry = raw as? [String: Any], (entry["had"] as? Bool) == true else { return nil }
        return entry["value"] as? Data
    }

    // MARK: Feature flags

    private static func set(_ flag: FeatureFlag, enabled: Bool, in dict: NSMutableDictionary) {
        let group: NSMutableDictionary
        if let existing = dict.object(forKey: flag.group) as? NSMutableDictionary {
            group = existing
        } else {
            group = NSMutableDictionary()
        }
        if flag.wrapped {
            let entry: NSMutableDictionary
            if let existing = group.object(forKey: flag.name) as? NSMutableDictionary {
                entry = existing
            } else {
                entry = NSMutableDictionary()
            }
            entry["Enabled"] = enabled
            group[flag.name] = entry
        } else {
            group[flag.name] = enabled
        }
        dict[flag.group] = group
    }

    // MARK: Plist helpers

    private static func boolValue(_ raw: Any?) -> Bool? {
        if let flag = raw as? Bool { return flag }
        if let number = raw as? NSNumber { return number.boolValue }
        return nil
    }

    private static func readPlist(atPath path: String) -> NSMutableDictionary? {
        guard let data = try? Data(contentsOf: URL(fileURLWithPath: path)) else { return nil }
        let plist = try? PropertyListSerialization.propertyList(from: data, options: [.mutableContainersAndLeaves], format: nil)
        return plist as? NSMutableDictionary
    }

    private static func readData(_ path: String) -> Data? {
        try? Data(contentsOf: URL(fileURLWithPath: path))
    }

    private static func serialize(_ dict: NSDictionary) -> Data? {
        try? PropertyListSerialization.data(fromPropertyList: dict, format: .binary, options: 0)
    }

    private enum WriteResult {
        case ok, failed, unverified
    }

    private static func write(_ data: Data, toPath path: String) -> WriteResult {
        do {
            try data.write(to: URL(fileURLWithPath: path), options: [])
        } catch {
            print("[LiquidGlass] write failed for \(path): \(error)")
            return .failed
        }
        guard let readback = try? Data(contentsOf: URL(fileURLWithPath: path)), readback == data else {
            print("[LiquidGlass] readback mismatch for \(path)")
            return .unverified
        }
        return .ok
    }
}
