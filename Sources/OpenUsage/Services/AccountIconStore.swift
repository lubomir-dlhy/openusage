import AppKit
import Foundation

/// Stores per-account custom icons as image files under
/// `~/Library/Application Support/OpenUsage/AccountIcons`, referenced by `ProviderAccount.iconFileName`.
///
/// Icons render as monochrome **template** images everywhere (matching the app's monochrome design
/// language and the menu-bar template requirement), so a transparent glyph reads best; an opaque image
/// becomes a solid silhouette.
@MainActor
enum AccountIconStore {
    private static var cache: [String: NSImage] = [:]
    /// Comfortably above the largest use, a 22 pt mark on a share card drawn at 4x.
    static let maxPixelSize = 256

    /// Storage directory (created on demand).
    static var directory: URL {
        let base = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("OpenUsage/AccountIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    /// Copy a user-picked image into storage for the given account; returns the stored file name to
    /// persist on the account. Replaces any previous icon for that account.
    static func save(imageAt sourceURL: URL, for accountID: String) throws -> String {
        // Read first, so a file that can't be read leaves the previous icon in place.
        let data = try Data(contentsOf: sourceURL)
        removeIcon(forAccountID: accountID)
        let ext = sourceURL.pathExtension.isEmpty ? "png" : sourceURL.pathExtension.lowercased()
        let fileName = "\(sanitize(accountID)).\(ext)"
        let dest = directory.appendingPathComponent(fileName)
        try data.write(to: dest, options: .atomic)
        cache[fileName] = nil
        return fileName
    }

    /// Load a stored icon by file name (cached). The file keeps its size; memory holds a small copy.
    static func image(named fileName: String) -> NSImage? {
        if let cached = cache[fileName] { return cached }
        let url = directory.appendingPathComponent(fileName)
        // Drains the full-size bitmap before returning.
        guard let icon = autoreleasepool(invoking: { NSImage(contentsOf: url).map(downscaled) }) else { return nil }
        cache[fileName] = icon
        return icon
    }

    private static func downscaled(_ image: NSImage) -> NSImage {
        guard let full = image.representations.max(by: { $0.pixelsWide < $1.pixelsWide }) else { return image }
        let longest = max(full.pixelsWide, full.pixelsHigh)
        guard longest > maxPixelSize else { return image }
        // Sized from pixels, not points: SwiftUI ignores a file's uneven DPI too.
        let width = max(1, full.pixelsWide * maxPixelSize / longest)
        let height = max(1, full.pixelsHigh * maxPixelSize / longest)
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.current?.imageInterpolation = .high
        image.draw(in: NSRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage().map { NSImage(cgImage: $0, size: image.size) } ?? image
    }

    /// Delete a stored icon file by name.
    static func delete(fileName: String) {
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(fileName))
        cache[fileName] = nil
    }

    /// Remove any icon file(s) belonging to an account id (any extension).
    static func removeIcon(forAccountID accountID: String) {
        let prefix = sanitize(accountID) + "."
        let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.lastPathComponent.hasPrefix(prefix) {
            try? FileManager.default.removeItem(at: file)
            cache[file.lastPathComponent] = nil
        }
    }

    private static func sanitize(_ accountID: String) -> String {
        String(accountID.map { $0.isLetter || $0.isNumber ? $0 : "_" })
    }
}
