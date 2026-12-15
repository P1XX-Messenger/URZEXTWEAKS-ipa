import Foundation

// MARK: - iOS 18 icon pack: the one icon catalog

/// One themed app: its bundle ID, its English Home Screen
/// label, and the asset-catalog imageset holding its icon.
struct IconPackApp: Identifiable, Hashable {
    /// e.g. "com.apple.mobilesafari".
    let bundleID: String
    /// English Home Screen label, e.g. "Safari".
    let displayName: String
    /// Asset catalog imageset name, e.g.
    /// "IconPackComAppleMobilesafari".
    let imagesetName: String

    var id: String { bundleID }
}

/// The 35 apps in the Beta pack, in the order they are
/// listed in BUILD-NOTES-ICONPACK.md §1 (pack order).
enum IconPackAssets {

    /// All 35 apps. The engine and the menu iterate this
    /// list — never a second copy of it.
    static let all: [IconPackApp] = [
        IconPackApp(bundleID: "com.apple.AppStore", displayName: "App Store", imagesetName: "IconPackComAppleAppStore"),
        IconPackApp(bundleID: "com.apple.Bridge", displayName: "Watch", imagesetName: "IconPackComAppleBridge"),
        IconPackApp(bundleID: "com.apple.FinalCutCamera", displayName: "Final Cut Camera", imagesetName: "IconPackComAppleFinalCutCamera"),
        IconPackApp(bundleID: "com.apple.FinalCutPro", displayName: "Final Cut Pro", imagesetName: "IconPackComAppleFinalCutPro"),
        IconPackApp(bundleID: "com.apple.FindMy", displayName: "Find My", imagesetName: "IconPackComAppleFindMy"),
        IconPackApp(bundleID: "com.apple.Fitness", displayName: "Fitness", imagesetName: "IconPackComAppleFitness"),
        IconPackApp(bundleID: "com.apple.Journal", displayName: "Journal", imagesetName: "IconPackComAppleJournal"),
        IconPackApp(bundleID: "com.apple.Keynote", displayName: "Keynote", imagesetName: "IconPackComAppleKeynote"),
        IconPackApp(bundleID: "com.apple.Maps", displayName: "Maps", imagesetName: "IconPackComAppleMaps"),
        IconPackApp(bundleID: "com.apple.MobileSMS", displayName: "Messages", imagesetName: "IconPackComAppleMobileSMS"),
        IconPackApp(bundleID: "com.apple.MobileStore", displayName: "iTunes Store", imagesetName: "IconPackComAppleMobileStore"),
        IconPackApp(bundleID: "com.apple.Music.Classical", displayName: "Classical", imagesetName: "IconPackComAppleMusicClassical"),
        IconPackApp(bundleID: "com.apple.Music", displayName: "Music", imagesetName: "IconPackComAppleMusic"),
        IconPackApp(bundleID: "com.apple.Notes", displayName: "Notes", imagesetName: "IconPackComAppleNotes"),
        IconPackApp(bundleID: "com.apple.Numbers", displayName: "Numbers", imagesetName: "IconPackComAppleNumbers"),
        IconPackApp(bundleID: "com.apple.Pages", displayName: "Pages", imagesetName: "IconPackComApplePages"),
        IconPackApp(bundleID: "com.apple.Passbook", displayName: "Wallet", imagesetName: "IconPackComApplePassbook"),
        IconPackApp(bundleID: "com.apple.Passwords", displayName: "Passwords", imagesetName: "IconPackComApplePasswords"),
        IconPackApp(bundleID: "com.apple.TestFlight", displayName: "TestFlight", imagesetName: "IconPackComAppleTestFlight"),
        IconPackApp(bundleID: "com.apple.calculator", displayName: "Calculator", imagesetName: "IconPackComAppleCalculator"),
        IconPackApp(bundleID: "com.apple.camera", displayName: "Camera", imagesetName: "IconPackComAppleCamera"),
        IconPackApp(bundleID: "com.apple.configurator", displayName: "Apple Configurator", imagesetName: "IconPackComAppleConfigurator"),
        IconPackApp(bundleID: "com.apple.freeform", displayName: "Freeform", imagesetName: "IconPackComAppleFreeform"),
        IconPackApp(bundleID: "com.apple.mail", displayName: "Mail", imagesetName: "IconPackComAppleMail"),
        IconPackApp(bundleID: "com.apple.mobilegarageband", displayName: "GarageBand", imagesetName: "IconPackComAppleMobilegarageband"),
        IconPackApp(bundleID: "com.apple.mobilephone", displayName: "Phone", imagesetName: "IconPackComAppleMobilephone"),
        IconPackApp(bundleID: "com.apple.mobilesafari", displayName: "Safari", imagesetName: "IconPackComAppleMobilesafari"),
        IconPackApp(bundleID: "com.apple.mobileslideshow", displayName: "Photos", imagesetName: "IconPackComAppleMobileslideshow"),
        IconPackApp(bundleID: "com.apple.mobiletimer", displayName: "Clock", imagesetName: "IconPackComAppleMobiletimer"),
        IconPackApp(bundleID: "com.apple.podcasts", displayName: "Podcasts", imagesetName: "IconPackComApplePodcasts"),
        IconPackApp(bundleID: "com.apple.reminders", displayName: "Reminders", imagesetName: "IconPackComAppleReminders"),
        // com.apple.rsvp is Apple Invites (Apple's bundle-ID
        // list: "Invites | com.apple.rsvp"). The Home Screen
        // label is "Invites".
        IconPackApp(bundleID: "com.apple.rsvp", displayName: "Invites", imagesetName: "IconPackComAppleRsvp"),
        IconPackApp(bundleID: "com.apple.shortcuts", displayName: "Shortcuts", imagesetName: "IconPackComAppleShortcuts"),
        IconPackApp(bundleID: "com.apple.stocks", displayName: "Stocks", imagesetName: "IconPackComAppleStocks"),
        IconPackApp(bundleID: "com.apple.weather", displayName: "Weather", imagesetName: "IconPackComAppleWeather"),
    ]

    /// Lookup by bundle ID, for callers that hold one.
    static func app(bundleID: String) -> IconPackApp? {
        all.first { $0.bundleID == bundleID }
    }
}
