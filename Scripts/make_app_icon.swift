import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

@main
struct MakeAppIcon {
    static func main() throws {
        guard CommandLine.arguments.count >= 3 else {
            throw NSError(domain: "MakeAppIcon", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Usage: make_app_icon <source.png> <output.png>"
            ])
        }

        let sourceURL = URL(fileURLWithPath: CommandLine.arguments[1])
        let outputURL = URL(fileURLWithPath: CommandLine.arguments[2])
        guard let imageSource = CGImageSourceCreateWithURL(sourceURL as CFURL, nil),
              let sourceImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
            throw NSError(domain: "MakeAppIcon", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Unable to read source image"
            ])
        }

        let canvasSize = 760
        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue
        guard let context = CGContext(
            data: nil,
            width: canvasSize,
            height: canvasSize,
            bitsPerComponent: 8,
            bytesPerRow: canvasSize * 4,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            throw NSError(domain: "MakeAppIcon", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "Unable to create icon canvas"
            ])
        }

        // One flat e-ink paper background replaces the original rounded card.
        context.setFillColor(red: 0.94, green: 0.94, blue: 0.90, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))

        // The device silhouette in the 760px source crop. Coordinates below
        // use a top-left origin so they remain easy to compare with the source.
        let subject = CGMutablePath()
        func point(_ x: CGFloat, _ topY: CGFloat) -> CGPoint {
            CGPoint(x: x, y: CGFloat(canvasSize) - topY)
        }
        subject.move(to: point(142, 91))
        subject.addLine(to: point(549, 56))
        subject.addLine(to: point(585, 80))
        subject.addLine(to: point(597, 680))
        subject.addLine(to: point(576, 706))
        subject.addLine(to: point(185, 722))
        subject.addLine(to: point(154, 701))
        subject.closeSubpath()

        context.saveGState()
        context.addPath(subject)
        context.clip()
        context.interpolationQuality = .high
        context.draw(sourceImage, in: CGRect(x: 0, y: 0, width: canvasSize, height: canvasSize))
        context.restoreGState()

        guard let outputImage = context.makeImage(),
              let destination = CGImageDestinationCreateWithURL(
                  outputURL as CFURL,
                  UTType.png.identifier as CFString,
                  1,
                  nil
              ) else {
            throw NSError(domain: "MakeAppIcon", code: 4, userInfo: [
                NSLocalizedDescriptionKey: "Unable to write icon image"
            ])
        }
        CGImageDestinationAddImage(destination, outputImage, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw NSError(domain: "MakeAppIcon", code: 5, userInfo: [
                NSLocalizedDescriptionKey: "Unable to finalize icon image"
            ])
        }
    }
}
