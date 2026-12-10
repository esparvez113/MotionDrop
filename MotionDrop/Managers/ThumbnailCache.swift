import AppKit
import AVFoundation

/// In-memory cache that retrieves or generates video thumbnails asynchronously.
final class ThumbnailCache {
    static let shared = ThumbnailCache()

    private let cache = NSCache<NSString, NSImage>()

    private init() {
        cache.countLimit = 60
    }

    /// Load thumbnail either from an image URL or by extracting a frame from the video URL.
    func thumbnail(for videoURL: URL, customThumbURL: URL? = nil) async -> NSImage? {
        let key = videoURL.absoluteString as NSString

        if let cached = cache.object(forKey: key) {
            return cached
        }

        // 1. Try custom thumbnail file first
        if let customThumbURL, FileManager.default.fileExists(atPath: customThumbURL.path) {
            if let image = NSImage(contentsOf: customThumbURL) {
                cache.setObject(image, forKey: key)
                return image
            }
        }

        // 2. Generate frame from video
        guard FileManager.default.fileExists(atPath: videoURL.path) else { return nil }

        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 320, height: 200)

        do {
            let (cgImage, _) = try await generator.image(
                at: CMTime(seconds: 0.5, preferredTimescale: 600)
            )
            let image = NSImage(
                cgImage: cgImage,
                size: NSSize(width: cgImage.width, height: cgImage.height)
            )
            cache.setObject(image, forKey: key)
            return image
        } catch {
            do {
                let (cgImage, _) = try await generator.image(at: .zero)
                let image = NSImage(
                    cgImage: cgImage,
                    size: NSSize(width: cgImage.width, height: cgImage.height)
                )
                cache.setObject(image, forKey: key)
                return image
            } catch {
                return nil
            }
        }
    }

    func clearCache() {
        cache.removeAllObjects()
    }
}
