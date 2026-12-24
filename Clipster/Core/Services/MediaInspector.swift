import Foundation
import AVFoundation
import CoreTransferable
import UniformTypeIdentifiers
import ImageIO

struct SelectedMedia: Sendable, Identifiable {
    let url: URL
    let duration: Double
    let bytes: Int64
    let thumbnail: Data?
    var id: URL { url }
    var durationLabel: String { MediaTime.string(duration) }
    var sizeLabel: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}

struct MediaInspector: Sendable {
    func inspect(_ url: URL) async throws -> SelectedMedia {
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let tracks = try await asset.loadTracks(withMediaType: .video)
        guard duration.isFinite, duration > 0, !tracks.isEmpty else { throw APIError.local("errors.checkVideo") }
        let values = try url.resourceValues(forKeys: [.fileSizeKey])
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 540, height: 960)
        var thumbnail: Data?
        if let frame = try? await generator.image(at: .zero) {
            let data = NSMutableData()
            if let output = CGImageDestinationCreateWithData(data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil) {
                CGImageDestinationAddImage(output, frame.image, nil)
                if CGImageDestinationFinalize(output) { thumbnail = data as Data }
            }
        }
        return SelectedMedia(url: url, duration: duration, bytes: Int64(values.fileSize ?? 0), thumbnail: thumbnail)
    }
}

struct MovieFile: Transferable, Sendable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(importedContentType: .movie) { received in
            let folder = try MediaFiles.directory("SelectedMedia")
            let target = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(received.file.pathExtension)
            try FileManager.default.copyItem(at: received.file, to: target)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: target.path)
            return MovieFile(url: target)
        }
    }
}
