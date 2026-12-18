import Foundation
import CryptoKit

let path = ProcessInfo.processInfo.environment["PHOTOSHRINK_RELEASE_KEY"].map { URL(fileURLWithPath: $0) }
    ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/PhotoShrink/release.key")
let publicFile = URL(fileURLWithPath: "Resources/release.pub")
if CommandLine.arguments.dropFirst().first == "--setup" {
    guard !FileManager.default.fileExists(atPath: publicFile.path) else {
        fatalError("Existing public key. Restore the matching private key from backup.")
    }
    try FileManager.default.createDirectory(at: path.deletingLastPathComponent(), withIntermediateDirectories: true,
                                            attributes: [.posixPermissions: 0o700])
    let key = Curve25519.Signing.PrivateKey()
    umask(0o077)
    try key.rawRepresentation.write(to: path, options: .withoutOverwriting)
    try key.publicKey.rawRepresentation.base64EncodedData().write(to: publicFile, options: .withoutOverwriting)
} else {
    let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(contentsOf: path))
    guard try key.publicKey.rawRepresentation.base64EncodedData() == Data(contentsOf: publicFile) else {
        fatalError("Release key mismatch")
    }
    if let file = CommandLine.arguments.dropFirst().first {
        let zip = URL(fileURLWithPath: file)
        try key.signature(for: Data(contentsOf: zip)).write(to: zip.appendingPathExtension("sig"))
    }
}
