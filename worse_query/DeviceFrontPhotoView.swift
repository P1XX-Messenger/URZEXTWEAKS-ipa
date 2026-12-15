import SwiftUI

// MARK: - Sandbox info card: real FRONT-view photo

enum DeviceFrontPhoto {

    /// The four front classes. `assetName` is nil when no
    /// verified real photo exists for the class yet.
    enum FrontClass: Equatable {
        case bigNotch
        case smallNotch
        case regularDynamicIsland
        case smallDynamicIsland

        /// Asset catalog name, e.g. "DeviceFrontSmallNotch".
        /// Nil = no verified photo — render nothing.
        var assetName: String? {
            switch self {
            case .bigNotch: return nil // MISSING — see §4
            case .smallNotch: return "DeviceFrontSmallNotch"
            case .regularDynamicIsland: return "DeviceFrontRegularDI"
            case .smallDynamicIsland: return nil // MISSING — see §4
            }
        }
    }

    struct Model: Equatable {
        /// e.g. "iPhone14,7".
        let productType: String
        /// e.g. "iPhone 14".
        let marketingName: String
        let frontClass: FrontClass
    }

    static let models: [Model] = [
        // Big notch — iPhone 11 / 12 (no photo yet).
        Model(productType: "iPhone12,1", marketingName: "iPhone 11", frontClass: .bigNotch),
        Model(productType: "iPhone12,3", marketingName: "iPhone 11 Pro", frontClass: .bigNotch),
        Model(productType: "iPhone12,5", marketingName: "iPhone 11 Pro Max", frontClass: .bigNotch),
        Model(productType: "iPhone13,1", marketingName: "iPhone 12 mini", frontClass: .bigNotch),
        Model(productType: "iPhone13,2", marketingName: "iPhone 12", frontClass: .bigNotch),
        Model(productType: "iPhone13,3", marketingName: "iPhone 12 Pro", frontClass: .bigNotch),
        Model(productType: "iPhone13,4", marketingName: "iPhone 12 Pro Max", frontClass: .bigNotch),
        // Small notch — iPhone 13 / 14, plus 16e / 17e.
        Model(productType: "iPhone14,2", marketingName: "iPhone 13 Pro", frontClass: .smallNotch),
        Model(productType: "iPhone14,3", marketingName: "iPhone 13 Pro Max", frontClass: .smallNotch),
        Model(productType: "iPhone14,4", marketingName: "iPhone 13 mini", frontClass: .smallNotch),
        Model(productType: "iPhone14,5", marketingName: "iPhone 13", frontClass: .smallNotch),
        Model(productType: "iPhone14,7", marketingName: "iPhone 14", frontClass: .smallNotch),
        Model(productType: "iPhone14,8", marketingName: "iPhone 14 Plus", frontClass: .smallNotch),
        Model(productType: "iPhone17,5", marketingName: "iPhone 16e", frontClass: .smallNotch),
        Model(productType: "iPhone18,5", marketingName: "iPhone 17e", frontClass: .smallNotch),
        // Regular Dynamic Island — 14 Pro, 15 / 16 / 17, Air.
        Model(productType: "iPhone15,2", marketingName: "iPhone 14 Pro", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone15,3", marketingName: "iPhone 14 Pro Max", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone15,4", marketingName: "iPhone 15", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone15,5", marketingName: "iPhone 15 Plus", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone16,1", marketingName: "iPhone 15 Pro", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone16,2", marketingName: "iPhone 15 Pro Max", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone17,1", marketingName: "iPhone 16 Pro", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone17,2", marketingName: "iPhone 16 Pro Max", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone17,3", marketingName: "iPhone 16", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone17,4", marketingName: "iPhone 16 Plus", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone18,1", marketingName: "iPhone 17 Pro", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone18,2", marketingName: "iPhone 17 Pro Max", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone18,3", marketingName: "iPhone 17", frontClass: .regularDynamicIsland),
        Model(productType: "iPhone18,4", marketingName: "iPhone Air", frontClass: .regularDynamicIsland),
    ]

    static func model(for productType: String) -> Model? {
        models.first { $0.productType == productType }
    }

    static var currentModel: Model? { model(for: machineName()) }

    static var currentAssetName: String? {
        currentModel?.frontClass.assetName
    }
}

// MARK: - The card photo view

struct DeviceFrontPhotoView: View {
    var body: some View {
        if let assetName = DeviceFrontPhoto.currentAssetName {
            Image(assetName)
                .resizable()
                .scaledToFit()
                .frame(maxHeight: 180)
                .frame(maxWidth: .infinity, alignment: .center)
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
    }
}
