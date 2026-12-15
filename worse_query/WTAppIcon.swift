import UIKit

// MARK: - Alternate app icons (v7.0)

enum WTAppIcon {
    static func alternateName(for language: WTLanguage) -> String? {
        switch language {
        case .enUS: return nil
        case .id: return "AppIcon-ID"
        case .vi: return "AppIcon-VN"
        case .ru: return "AppIcon-RU"
        case .zhHans: return "AppIcon-CN"
        case .ar: return "AppIcon-AR"
        case .ptBR: return "AppIcon-BR"
        case .es: return "AppIcon-ES"
        case .fr: return "AppIcon-FR"
        case .eu: return nil
        case .ms: return "AppIcon-MY"
        case .msBN: return "AppIcon-BN"
        case .enSG: return "AppIcon-SG"
        case .fa: return "AppIcon-IR"
        case .ro: return "AppIcon-RO"
        case .ur: return "AppIcon-PK"
        case .zhHK: return "AppIcon-HK"
        case .enPG: return "AppIcon-PG"
        case .enNG: return "AppIcon-NG"
        case .koKP: return "AppIcon-KP"
        case .system: return alternateName(for: WTSystemLanguage.resolve())
        }
    }

    static func apply(for language: WTLanguage) {
        apply(desired: alternateName(for: language), retried: false)
    }

    private static func apply(desired: String?, retried: Bool) {
        guard UIApplication.shared.supportsAlternateIcons else { return }
        guard UIApplication.shared.alternateIconName != desired else { return }
        UIApplication.shared.setAlternateIconName(desired) { error in
            if let error {
                print("[WTIcon] setAlternateIconName failed (want \(desired ?? "primary")): \(error)")
                guard !retried else {
                    print("[WTIcon] icon change failed after retry — icon stays \(UIApplication.shared.alternateIconName ?? "primary").")
                    return
                }
                print("[WTIcon] retrying icon change in 1s…")
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                    let current = WTLanguage(rawValue: UserDefaults.standard.string(forKey: WTLangStore.defaultsKey) ?? "en-US") ?? .enUS
                    guard alternateName(for: current) == desired else {
                        print("[WTIcon] language changed again — skipping the stale icon retry.")
                        return
                    }
                    apply(desired: desired, retried: true)
                }
            } else {
                print("[WTIcon] icon changed to \(desired ?? "primary").")
            }
        }
    }
}

// MARK: - In-app header icon (v7.0)
enum WTHeaderIcon {
    /// Bundle-root PNG name for the current language's icon.
    static func imageName(for language: WTLanguage) -> String {
        switch language {
        case .enUS: return "AppIcon-US"
        case .id: return "AppIcon-ID"
        case .vi: return "AppIcon-VN"
        case .ru: return "AppIcon-RU"
        case .zhHans: return "AppIcon-CN"
        case .ar: return "AppIcon-AR"
        case .ptBR: return "AppIcon-BR"
        case .es: return "AppIcon-ES"
        case .fr: return "AppIcon-FR"
        case .eu: return "AppIcon-US"
        case .ms: return "AppIcon-MY"
        case .msBN: return "AppIcon-BN"
        case .enSG: return "AppIcon-SG"
        case .fa: return "AppIcon-IR"
        case .ro: return "AppIcon-RO"
        case .ur: return "AppIcon-PK"
        case .zhHK: return "AppIcon-HK"
        case .enPG: return "AppIcon-PG"
        case .enNG: return "AppIcon-NG"
        case .koKP: return "AppIcon-KP"
        case .system: return imageName(for: WTSystemLanguage.resolve())
        }
    }

    static func image(for language: WTLanguage) -> UIImage {
        let name = imageName(for: language)
        if let image = UIImage(named: name) { return image }
        if let url = Bundle.main.url(forResource: name, withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) { return image }
        return UIImage(named: "AppIconDisplay") ?? UIImage()
    }
}
