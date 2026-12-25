import CoreGraphics
import CoreImage
import Foundation
import Vision

// MARK: - PosterBoard depth effect (subject in front of the Lock Screen clock)

/// PosterBoard draws the Floating layer of a wallpaper above the Lock Screen
/// clock. Putting the foreground subject there gives a .tendies wallpaper the
/// depth effect: the subject overlaps the clock instead of sitting behind it.
/// The subject is cut out on-device with Vision's foreground instance mask.
enum PosterBoardDepth {
    /// Returns a transparent cutout of the foreground subject, pixel-aligned
    /// to `image`, or nil when no subject was found or the mask could not be
    /// rendered. The caller keeps the blank Floating layer in that case.
    static func subjectCutout(from image: CGImage) -> CGImage? {
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        do {
            try handler.perform([request])
        } catch {
            print("[PosterBoard] depth: the Vision request failed: \(error)")
            return nil
        }
        guard let observation = request.results?.first, !observation.allInstances.isEmpty else {
            print("[PosterBoard] depth: no foreground subject was found")
            return nil
        }
        let maskBuffer: CVPixelBuffer
        do {
            maskBuffer = try observation.generateScaledMaskForImage(forInstances: observation.allInstances, from: handler)
        } catch {
            print("[PosterBoard] depth: the mask could not be generated: \(error)")
            return nil
        }

        let input = CIImage(cgImage: image)
        var mask = CIImage(cvPixelBuffer: maskBuffer)
        // The scaled mask should already match the image; rescale it when it does not.
        if mask.extent.width > 0, mask.extent.height > 0 {
            let factorX = input.extent.width / mask.extent.width
            let factorY = input.extent.height / mask.extent.height
            if abs(factorX - 1) > 0.01 || abs(factorY - 1) > 0.01 {
                mask = mask.transformed(by: CGAffineTransform(scaleX: factorX, y: factorY))
            }
        }
        guard let blend = CIFilter(name: "CIBlendWithMask") else { return nil }
        blend.setValue(input, forKey: kCIInputImageKey)
        blend.setValue(CIImage(color: .clear).cropped(to: input.extent), forKey: kCIInputBackgroundImageKey)
        blend.setValue(mask, forKey: kCIInputMaskImageKey)
        guard let output = blend.outputImage?.cropped(to: input.extent) else {
            print("[PosterBoard] depth: the mask could not be composited")
            return nil
        }
        let context = CIContext(options: [.useSoftwareRenderer: false])
        guard let cutout = context.createCGImage(output, from: input.extent) else {
            print("[PosterBoard] depth: the cutout could not be rendered")
            return nil
        }
        print("[PosterBoard] depth: subject cutout \(cutout.width)x\(cutout.height)")
        return cutout
    }
}
