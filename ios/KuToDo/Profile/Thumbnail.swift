import Foundation
import CoreGraphics
import ImageIO

struct Thumbnail {
    let image: CGImage
    let rgba: Data

    init(_ data: Data) throws {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 512
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let photo = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: 96, height: 96, bitsPerComponent: 8,
                                      bytesPerRow: 384, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let scale = 96 / CGFloat(min(photo.width, photo.height))
        let width = CGFloat(photo.width) * scale
        let height = CGFloat(photo.height) * scale
        context.setFillColor(gray: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 96, height: 96))
        context.interpolationQuality = .high
        context.draw(photo, in: CGRect(x: (96 - width) / 2, y: (96 - height) / 2, width: width, height: height))
        guard let result = context.makeImage(), let bytes = context.data else { throw CocoaError(.fileReadCorruptFile) }
        image = result
        rgba = Data(bytes: bytes, count: 96 * 384)
    }
}
