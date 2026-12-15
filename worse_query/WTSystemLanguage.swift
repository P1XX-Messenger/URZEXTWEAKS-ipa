
import Foundation

enum WTSystemLanguage {

    static func resolve(preferredLanguages: [String] = Locale.preferredLanguages) -> WTLanguage {
        for tag in preferredLanguages {
            if let match = match(tag) { return match }
        }
        return .enUS
    }

    // MARK: - Private

    /// One tag -> one language, or nil when the tag has no
    /// WorkTweaks table. Never returns .system.
    private static func match(_ tag: String) -> WTLanguage? {
        let parts = tag.split(whereSeparator: { $0 == "-" || $0 == "_" }).map(String.init)
        guard let rawLanguage = parts.first, !rawLanguage.isEmpty else { return nil }
        let language = rawLanguage.lowercased()
        // Script: the 4-letter subtag ("Hant", "Hans").
        // Region: the 2-letter (or 3-digit) subtag after it.
        var script: String?
        var region: String?
        for part in parts.dropFirst() {
            if part.count == 4, script == nil, part.allSatisfy({ $0.isLetter }) {
                script = part.capitalized
            } else if (part.count == 2 || part.count == 3), region == nil {
                region = part.uppercased()
            }
        }
        // Canonical full tag, e.g. "zh-Hant-HK", "pt-BR".
        var canonical = language
        if let script { canonical += "-\(script)" }
        if let region { canonical += "-\(region)" }

        // 1. Exact full-tag match (case-insensitive).
        for candidate in WTLanguage.allCases where candidate != .system {
            if candidate.rawValue.lowercased() == canonical.lowercased() {
                return candidate
            }
        }

        // 2. Language + script (Chinese only).
        if language == "zh" {
            if script == "Hant" { return .zhHK }
            if script == "Hans" { return .zhHans }
            // 3. Language + region (Chinese only).
            if region == "TW" || region == "MO" { return .zhHK }
            if region == "CN" || region == "SG" || region == "MY" { return .zhHans }
        }

        // 4. Base language. "in" is the legacy ISO code for
        // Indonesian (iOS now reports "id").
        switch language {
        case "id", "in": return .id
        case "vi": return .vi
        case "ru": return .ru
        case "ar": return .ar
        case "es": return .es
        case "fr": return .fr
        case "eu": return .eu
        case "ms": return .ms
        case "fa": return .fa
        case "ro": return .ro
        case "ur": return .ur
        case "ko": return .koKP
        case "pt": return .ptBR
        case "en": return .enUS
        case "zh": return .zhHans
        default: return nil
        }
    }
}
