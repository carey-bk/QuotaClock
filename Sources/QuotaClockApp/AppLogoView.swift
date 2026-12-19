import SwiftUI
import AppKit
import ImageIO
import QuotaCore

/// Decode at the destination's backing-pixel size rather than minifying a
/// 1254-pixel GPU texture. This preserves the thin dial and transparent rim,
/// and the artwork, 12 MB when decoded in full, does not stay in memory.
struct AppLogoView: View {
    let style: AppLogoStyle
    let size: CGFloat
    @Environment(\.displayScale) private var scale
    private static let cache = NSCache<NSString, NSImage>()

    static func image(_ style: AppLogoStyle, size: CGFloat, scale: CGFloat) -> NSImage {
        let name = style == .classic ? "LogoClassic" : "LogoGlow"
        let key = "\(name)-\(Int(ceil(size * scale)))" as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let result = autoreleasepool { decoded(name, size: size, scale: scale) }
        cache.setObject(result, forKey: key)
        return result
    }
    private static func decoded(_ name: String, size: CGFloat, scale: CGFloat) -> NSImage {
        // Unlike a named image, one from the bundle is not kept for later.
        let original = Bundle.main.image(forResource: name) ?? NSImage(named: name) ?? NSImage(), pixels = Int(ceil(size * scale))
        guard let data = original.tiffRepresentation,
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              let bitmap = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: pixels,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary) else { return original }
        return NSImage(cgImage: bitmap, size: NSSize(width: size, height: size))
    }
    var body: some View {
        Image(nsImage: Self.image(style, size: size, scale: scale)).resizable().interpolation(.high)
            .scaledToFit().frame(width: size, height: size)
            .accessibilityLabel("QuotaClock")
    }
}
