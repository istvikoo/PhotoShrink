import Foundation
import ImageIO

@main
struct Checks {
    @MainActor static func main() async throws {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: dir) }
        let src = dir.appendingPathComponent("photo.png")
        try fm.copyItem(at: URL(fileURLWithPath: "docs/screenshot.png"), to: src)
        let options = CompressOptions(megapixels: 0.1, format: .original, quality: 0.8, keepMetadata: false, outputDir: dir)
        let first = try Compressor.compress(src, options: options)
        precondition(first.url.lastPathComponent == "photo (2).png" && first.bytes > 0)
        let second = try Compressor.compress(src, options: options, replacing: first)
        precondition(second.url == first.url)
        let other = dir.appendingPathComponent("other")
        let long = dir.appendingPathComponent(String(repeating: "a", count: 251) + ".png")
        try fm.copyItem(at: src, to: long)
        try fm.createDirectory(at: other, withIntermediateDirectories: false)
        try fm.copyItem(at: long, to: other.appendingPathComponent(long.lastPathComponent))
        let changed = CompressOptions(megapixels: 0.1, format: .original, quality: 0.8, keepMetadata: false, outputDir: other)
        do {
            _ = try Compressor.compress(long, options: changed, replacing: second)
            fatalError("Expected name collision failure")
        } catch CompressError.cannotWrite {}
        precondition(fm.fileExists(atPath: second.url.path))
        try Data("edited".utf8).write(to: second.url, options: .atomic)
        let third = try Compressor.compress(src, options: options, replacing: second)
        precondition(third.url != second.url)
        let gif = dir.appendingPathComponent("animated.gif")
        let dst = CGImageDestinationCreateWithURL(gif as CFURL, "com.compuserve.gif" as CFString, 2, nil)!
        let frame = Compressor.thumbnail(of: src, maxPixels: 32)!
        for _ in 0..<2 { CGImageDestinationAddImage(dst, frame, nil) }
        precondition(CGImageDestinationFinalize(dst))
        do {
            _ = try Compressor.compress(gif, options: options)
            fatalError("Expected multiple frames")
        } catch CompressError.multipleImages {}
        let model = AppModel.shared
        model.add([src])
        while model.scansRunning > 0 { await Task.yield() }
        model.add([long])
        model.process(options)
        precondition(!model.isProcessing)
        model.clear()
        model.add([src, src])
        model.add([src])
        while model.scansRunning > 0 { await Task.yield() }
        precondition(model.items.count == 1 && model.items.first?.url == src.standardizedFileURL)
        Updater.shared.state = .installing
        model.process(options)
        precondition(!model.isProcessing)
        Updater.shared.state = .idle
        for _ in 0..<2 {
            model.process(options)
            while model.isProcessing { await Task.yield() }
            let item = model.items[0]
            precondition(item.isDone && model.folderCount == 1 && model.savedBytes == item.originalBytes - item.result!.bytes)
        }
        model.remove(model.items[0].id)
        precondition(model.folderCount == 0 && model.savedBytes == 0)
        let zip = URL(fileURLWithPath: CommandLine.arguments[1])
        let sig = try Data(contentsOf: zip.appendingPathExtension("sig"))
        try Updater.verifyArchive(zip, signature: sig)
        try Data("changed".utf8).write(to: zip)
        do {
            try Updater.verifyArchive(zip, signature: sig)
            fatalError("Accepted modified archive")
        } catch UpdateError.wrongApp {}
        print("Checks passed")
    }
}
