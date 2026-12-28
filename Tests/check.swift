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

        func shrink(_ url: URL, _ format: OutputFormat, mp: Double, quality: Double = 1, metadata: Bool = true,
                    to out: URL, replacing old: CompressResult? = nil) throws -> CompressResult {
            try Compressor.compress(url, options: CompressOptions(megapixels: mp, format: format, quality: quality,
                                                                  keepMetadata: metadata, outputDir: out), replacing: old)
        }
        let jpeg = try shrink(src, .jpeg, mp: 2, quality: 0.3, to: dir)
        let heic = try shrink(src, .heic, mp: 2, quality: 0.3, to: dir)
        let none = dir.appendingPathComponent("none"), saved = dir.appendingPathComponent("saved")
        // A copy that would only grow is skipped and leaves nothing behind, not even a folder.
        // 1.1 MP trims these 1.13 MP files by under 5% per side, which doesn't count as a resize.
        for (file, format) in [(jpeg, OutputFormat.jpeg), (jpeg, .heic), (jpeg, .original), (heic, .heic)] {
            do {
                _ = try shrink(file.url, format, mp: 1.1, to: none)
                fatalError("Expected no gain")
            } catch CompressError.notSmaller {}
        }
        precondition(!fm.fileExists(atPath: none.path))
        // A bigger copy is still saved when it is a requested JPEG, has no metadata or is really resized.
        let converted = try shrink(heic.url, .jpeg, mp: 1.1, to: saved)
        let stripped = try shrink(jpeg.url, .jpeg, mp: 1.1, metadata: false, to: saved)
        let resized = try shrink(jpeg.url, .jpeg, mp: 0.9, to: saved)
        precondition(converted.bytes > heic.bytes && stripped.bytes > jpeg.bytes && resized.bytes > jpeg.bytes)

        // File dates follow the metadata switch, and our own file is still recognised afterwards.
        let created = Date(timeIntervalSince1970: 1_700_000_000), modified = Date(timeIntervalSince1970: 1_500_000_000)
        try fm.setAttributes([.modificationDate: modified], ofItemAtPath: jpeg.url.path)
        try fm.setAttributes([.creationDate: created], ofItemAtPath: jpeg.url.path)
        let dated = try shrink(jpeg.url, .jpeg, mp: 0.1, to: saved)
        let dates = try fm.attributesOfItem(atPath: dated.url.path)
        precondition(dates[.creationDate] as? Date == created && dates[.modificationDate] as? Date == modified)
        let redone = try shrink(jpeg.url, .jpeg, mp: 0.1, to: saved, replacing: dated)
        precondition(redone.url == dated.url)
        let undated = try shrink(jpeg.url, .jpeg, mp: 0.1, metadata: false, to: saved)
        precondition(undated.modified != modified)
        // Changed in place with the date put back: not ours any more, so it must not be replaced.
        try Data("edited".utf8).write(to: redone.url)
        try fm.setAttributes([.modificationDate: modified], ofItemAtPath: redone.url.path)
        let besideEdited = try shrink(jpeg.url, .jpeg, mp: 0.1, to: saved, replacing: redone)
        precondition(besideEdited.url != redone.url)

        // Memory card: exFAT has no one-step "rename unless the name is taken".
        // Photos with one name (RAW + JPEG pairs) can finish at the same time and must not replace each other.
        let card = URL(fileURLWithPath: CommandLine.arguments[2]).appendingPathComponent("out")
        let toCard = CompressOptions(megapixels: 0.1, format: .jpeg, quality: 0.8, keepMetadata: true, outputDir: card)
        let onCard = try await withThrowingTaskGroup(of: CompressResult.self) { group in
            for _ in 0..<8 { group.addTask { try Compressor.compress(src, options: toCard) } }
            return try await group.reduce(into: [CompressResult]()) { $0.append($1) }
        }
        precondition(Set(onCard.map(\.url)).count == 8)
        precondition(onCard.allSatisfy { Compressor.info(of: $0.url)?.bytes == $0.bytes })
        let redoneOnCard = try shrink(src, .jpeg, mp: 0.3, to: card, replacing: onCard[0])
        precondition(redoneOnCard.url == onCard[0].url)
        let cardFiles = try fm.contentsOfDirectory(atPath: card.path).filter { !$0.hasPrefix("._") }
        precondition(cardFiles.count == 8)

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
        // A skipped photo counts as done and keeps the file from an earlier run.
        model.add([jpeg.url])
        while model.scansRunning > 0 { await Task.yield() }
        let noGain = CompressOptions(megapixels: 1.1, format: .jpeg, quality: 1, keepMetadata: true, outputDir: none)
        for (run, files) in [(noGain, 0), (options, 1), (noGain, 1)] {
            model.process(run)
            while model.isProcessing { await Task.yield() }
            precondition(model.items[0].isDone && model.folderCount == files)
            precondition((model.items[0].result.map { fm.fileExists(atPath: $0.url.path) } ?? false) == (files == 1))
        }
        guard case .skipped = model.items[0].status else { fatalError("Expected a skipped photo") }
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
