import UIKit

// MARK: - Icon pack style (the bundled artwork, plain or iOS 6 glossed)

/// Two looks for the same icon pack: the iOS 18 artwork as it comes, or
/// that artwork dressed in the old iOS 6 gloss and rounded bezel.
enum IconPackStyle: String, CaseIterable, Identifiable {
    case ios18 = "ios18"
    case ios6 = "ios6"

    var id: String { rawValue }

    static let defaultsKey = "wt.iconPackStyle"

    /// The style picked in the icon pack page (applies on the next Apply).
    static var current: IconPackStyle {
        IconPackStyle(rawValue: UserDefaults.standard.string(forKey: defaultsKey) ?? "") ?? .ios18
    }

    var title: String {
        switch self {
        case .ios18: return "iOS 18 Icons"
        case .ios6: return "iOS 6 Style"
        }
    }

    /// The icon for an app in the given style — nil when the artwork is
    /// missing from the app bundle.
    static func styledImage(for app: IconPackApp, style: IconPackStyle) -> UIImage? {
        guard let base = UIImage(named: app.imagesetName) else { return nil }
        guard style == .ios6 else { return base }
        return ios6Glossed(base)
    }

    /// iOS 6 look: corners rounded out, the glossy light arc across the
    /// top half, and the thin dark bezel around the edge.
    static func ios6Glossed(_ image: UIImage) -> UIImage {
        let side = max(image.size.width, image.size.height)
        let size = CGSize(width: side, height: side)
        let format = UIGraphicsImageRendererFormat()
        format.scale = image.scale
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            let cg = context.cgContext
            let rect = CGRect(origin: .zero, size: size)
            let rounded = UIBezierPath(roundedRect: rect, cornerRadius: side * 0.2237)

            cg.saveGState()
            rounded.addClip()
            image.draw(in: rect)

            // The gloss: a curved white gradient over the top half.
            let gloss = UIBezierPath()
            let glossBottom = side * 0.5
            gloss.move(to: CGPoint(x: 0, y: glossBottom))
            gloss.addCurve(to: CGPoint(x: side, y: glossBottom),
                           controlPoint1: CGPoint(x: side * 0.28, y: side * 0.72),
                           controlPoint2: CGPoint(x: side * 0.72, y: side * 0.72))
            gloss.addLine(to: CGPoint(x: side, y: 0))
            gloss.addLine(to: CGPoint(x: 0, y: 0))
            gloss.close()
            gloss.addClip()

            let colors = [
                UIColor(white: 1, alpha: 0.55).cgColor,
                UIColor(white: 1, alpha: 0.16).cgColor,
                UIColor(white: 1, alpha: 0.02).cgColor,
            ] as CFArray
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: colors,
                                         locations: [0, 0.55, 1]) {
                cg.drawLinearGradient(gradient,
                                      start: .zero,
                                      end: CGPoint(x: 0, y: glossBottom),
                                      options: [])
            }
            cg.restoreGState()

            // The thin dark bezel around the icon.
            cg.saveGState()
            rounded.addClip()
            rounded.lineWidth = max(2, side * 0.012)
            UIColor(white: 0, alpha: 0.18).setStroke()
            rounded.stroke()
            cg.restoreGState()
        }
    }
}
