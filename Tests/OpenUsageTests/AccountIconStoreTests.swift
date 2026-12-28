import AppKit
import Foundation
import Testing
@testable import OpenUsage

@MainActor
struct AccountIconStoreTests {
    /// Writes tiny valid PNG data to a temp file and returns its URL.
    private func makeTempPNG(extension ext: String = "png") throws -> URL {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 4, pixelsHigh: 4,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        )!
        let png = rep.representation(using: .png, properties: [:])!
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ou-icon-\(UUID().uuidString).\(ext)")
        try png.write(to: url)
        return url
    }

    @Test func saveLoadDeleteRoundTrip() throws {
        let source = try makeTempPNG()
        defer { try? FileManager.default.removeItem(at: source) }
        let accountID = "claude#test-\(UUID().uuidString)"

        let fileName = try AccountIconStore.save(imageAt: source, for: accountID)
        #expect(fileName.hasSuffix(".png"))
        #expect(AccountIconStore.image(named: fileName) != nil)

        AccountIconStore.delete(fileName: fileName)
        #expect(AccountIconStore.image(named: fileName) == nil)
    }

    @Test func savingReplacesPreviousIconForAccount() throws {
        let accountID = "codex#test-\(UUID().uuidString)"
        let first = try makeTempPNG(); defer { try? FileManager.default.removeItem(at: first) }
        let second = try makeTempPNG(extension: "tiff"); defer { try? FileManager.default.removeItem(at: second) }

        let firstName = try AccountIconStore.save(imageAt: first, for: accountID)
        let secondName = try AccountIconStore.save(imageAt: second, for: accountID)
        #expect(firstName != secondName)
        #expect(AccountIconStore.image(named: firstName) == nil)
        #expect(AccountIconStore.image(named: secondName) != nil)

        #expect(try AccountIconStore.save(imageAt: second, for: accountID) == secondName)
        AccountIconStore.removeIcon(forAccountID: accountID)
        #expect(AccountIconStore.image(named: secondName) == nil)
    }

    @Test func failedSaveKeepsPreviousIcon() throws {
        let accountID = "claude#test-\(UUID().uuidString)"
        let source = try makeTempPNG(); defer { try? FileManager.default.removeItem(at: source) }
        let fileName = try AccountIconStore.save(imageAt: source, for: accountID)
        defer { AccountIconStore.removeIcon(forAccountID: accountID) }

        let missing = source.deletingLastPathComponent().appendingPathComponent("missing-\(UUID().uuidString).png")
        #expect(throws: (any Error).self) { try AccountIconStore.save(imageAt: missing, for: accountID) }

        #expect(AccountIconStore.image(named: fileName) != nil)
    }

    /// The left half is opaque and the right half clear, so a flipped or stretched copy is caught.
    private func makeHalfOpaquePNG(width: Int, height: Int) throws -> URL {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        let rep = NSBitmapImageRep(cgImage: try #require(context.makeImage()))
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("ou-icon-\(UUID().uuidString).png")
        try #require(rep.representation(using: .png, properties: [:])).write(to: url)
        return url
    }

    @Test func largeIconKeepsOnlyASmallCopyInMemory() throws {
        let accountID = "claude#test-\(UUID().uuidString)"
        let source = try makeHalfOpaquePNG(width: 2000, height: 1000)
        defer { try? FileManager.default.removeItem(at: source) }
        let fileName = try AccountIconStore.save(imageAt: source, for: accountID)
        defer { AccountIconStore.removeIcon(forAccountID: accountID) }

        let image = try #require(AccountIconStore.image(named: fileName))
        #expect(image.representations.count == 1)
        #expect(image.size == NSImage(contentsOf: source)?.size)

        let bitmap = NSBitmapImageRep(cgImage: try #require(image.cgImage(forProposedRect: nil, context: nil, hints: nil)))
        #expect(bitmap.pixelsWide == AccountIconStore.maxPixelSize)
        #expect(bitmap.pixelsHigh == AccountIconStore.maxPixelSize / 2)
        #expect(bitmap.colorAt(x: 10, y: 60)?.alphaComponent == 1)
        #expect(bitmap.colorAt(x: 245, y: 60)?.alphaComponent == 0)
        #expect(AccountIconStore.image(named: fileName) === image)

        let stored = try Data(contentsOf: AccountIconStore.directory.appendingPathComponent(fileName))
        #expect(stored == (try Data(contentsOf: source)))
    }

    @Test func smallIconIsLoadedUnchanged() throws {
        let accountID = "claude#test-\(UUID().uuidString)"
        let source = try makeHalfOpaquePNG(width: 256, height: 128)
        defer { try? FileManager.default.removeItem(at: source) }
        let fileName = try AccountIconStore.save(imageAt: source, for: accountID)
        defer { AccountIconStore.removeIcon(forAccountID: accountID) }

        let rep = try #require(AccountIconStore.image(named: fileName)?.representations.first as? NSBitmapImageRep)
        #expect(rep.pixelsWide == 256)
        #expect(rep.pixelsHigh == 128)
    }

    @Test func providerUsesCustomIconWhenSet() {
        let custom = ProviderAccount(id: "claude#9", providerID: "claude", label: "Work", configDir: nil, iconFileName: "x.png")
        #expect(ClaudeProvider(account: custom).provider.icon == .customFile("x.png"))
        #expect(ClaudeProvider(account: .makeDefault(providerID: "claude")).provider.icon == .providerMark("claude"))

        let codexCustom = ProviderAccount(id: "codex#9", providerID: "codex", label: "Work", configDir: nil, iconFileName: "y.png")
        #expect(CodexProvider(account: codexCustom).provider.icon == .customFile("y.png"))
    }
}
