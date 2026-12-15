// Credit, description and license notice for the iOS 18 icon pack feature.
// redistributes them under GPL-3.0. WorkTweaks is AGPL-3.0; GPLv3 §13
// permits combining GPL-3.0 code/material into an AGPL-3.0 work, which
// is the same combination already used for the other GPL components
// (worse_query, iOS-18-icon-pack) credited in License & Credits.

import Foundation

/// Credit + description + license text for the iOS 18 icon pack.
enum IconPackCredit {

    /// Short credit line, shown in the icon-pack menu and in License & Credits.
    static let creditLine =
        "iOS 18 icon pack — by catwithabaloon"

    /// Author / source link.
    static let authorURL = "https://github.com/catwithabaloon/iOS-18-icon-pack"

    /// License of the icon pack.
    static let license = "GPL-3.0"

    /// One-line description of the feature for the menu.
    static let featureDescription =
        "Replace your home-screen app icons with the iOS 18 icon set, applied as WebClip bookmarks through a partial restore."

    /// Longer description shown at the top of the icon-pack menu.
    static let menuDescription =
        "This pack contains 35 iOS 18 app icons, one per app, applied as WebClip bookmarks on your Home Screen through a partial restore. Your original apps stay installed — the bookmarks open the same apps with the new icons."

    /// Honest provenance note, shown under the description.
    static let provenanceNote =
        "The icon artwork is Apple's. The icons were extracted by catwithabaloon from a jailbroken iPhone 13 with Filza and are redistributed under the GPL-3.0 license."

    /// License line for LicenseView.swift (see PATCHES-ICONPACK.md §1).
    static let licenseLine =
        "iOS 18 icon pack — catwithabaloon — GPL-3.0"

    /// Premium-only message for the menu lock card and the Apply-button guard.
    static let premiumOnlyMessage = "The iOS 18 icon pack is Premium only — there is no free use."

    /// Full credit block for License & Credits (title + detail).
    static let licenseDetail =
        "35 iOS 18 app icons from the Beta pack of catwithabaloon/iOS-18-icon-pack. The artwork is Apple's, extracted by the author from a jailbroken iPhone 13 with Filza and redistributed under GPL-3.0."
}
