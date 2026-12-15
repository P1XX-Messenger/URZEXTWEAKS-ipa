import SwiftUI

// MARK: - Dynamic Island phone frame

// MARK: - The island pill

struct DynamicIslandPill: View {
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let pillWidth = width * 0.32
            Capsule()
                .fill(.black)
                .frame(width: pillWidth, height: pillWidth * 0.30)
                .position(x: width / 2, y: width * 0.105)
        }
    }
}

// MARK: - The generic frame

struct DynamicIslandPhoneFrame: View {
    let image: UIImage?

    /// The bezel color: always black, in both modes.
    private var bezelColor: Color { .black }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let bezel = width * 0.03
            ZStack {
                RoundedRectangle(cornerRadius: width * 0.11, style: .continuous)
                    .fill(bezelColor)
                    .overlay(
                        RoundedRectangle(cornerRadius: width * 0.11, style: .continuous)
                            .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                    )
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width - bezel * 2, height: geo.size.height - bezel * 2)
                        .clipShape(RoundedRectangle(cornerRadius: width * 0.085, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: width * 0.085, style: .continuous)
                        .fill(Color(.systemGroupedBackground))
                        .frame(width: width - bezel * 2, height: geo.size.height - bezel * 2)
                }
                DynamicIslandPill()
            }
        }
        .aspectRatio(1170.0 / 2532.0, contentMode: .fit)
    }
}

// MARK: - The RestoreMode screen, notch removed

enum RestoreModeScreen {
    static let screenRect = CGRect(x: 80, y: 160, width: 480, height: 1020)

    static func croppedImage() -> UIImage? {
        guard let image = UIImage(named: "RestoreMode"),
              let cgImage = image.cgImage,
              let cropped = cgImage.cropping(to: screenRect) else { return nil }
        return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
    }
}

struct RestoreModeInDynamicIslandFrame: View {
    private static let screenImage: UIImage? = RestoreModeScreen.croppedImage()

    var body: some View {
        DynamicIslandPhoneFrame(image: Self.screenImage)
    }
}

// MARK: - Bare screenshots (Disable OTA)

struct ScreenPhotoInDynamicIslandFrame: View {
    /// Asset catalog image name of the bare screenshot.
    let assetName: String

    var body: some View {
        DynamicIslandPhoneFrame(image: UIImage(named: assetName))
    }
}
