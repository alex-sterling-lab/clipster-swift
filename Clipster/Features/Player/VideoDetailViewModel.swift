import Foundation
import Observation
import AVFoundation
import Photos

@MainActor
@Observable
final class VideoDetailViewModel {
    var player: AVPlayer?
    var localURL: URL?
    var error: String?
    var saving = false
    var saved = false
    var playing = true
    var time = 0.0
    var duration = 1.0
    var loading = true
    private var observer: Any?

    func load(project: VideoProject, store: ProjectMediaStore) async {
        guard player == nil else { return }
        loading = true
        defer { loading = false }
        do {
            guard let path = project.resultURL else { throw APIError.local("api.notReady") }
            let url = try await store.file(path: path)
            try Task.checkCancellation()
            localURL = url
            let asset = AVURLAsset(url: url)
            let seconds = try await asset.load(.duration).seconds
            duration = seconds.isFinite ? max(0.01, seconds) : 1
            let next = AVPlayer(playerItem: AVPlayerItem(asset: asset))
            player = next
            observer = next.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { [weak self] value in
                let seconds = value.seconds
                Task { @MainActor [weak self] in
                    guard let self, seconds.isFinite else { return }
                    self.time = min(seconds, self.duration)
                    if seconds >= self.duration - 0.05 { self.playing = false }
                }
            }
            next.play()
        } catch is CancellationError { }
        catch { self.error = error.localizedDescription }
    }
    func toggle() {
        guard let player else { return }
        if playing { player.pause(); playing = false }
        else {
            if time >= duration - 0.1 { seek(0) }
            player.play()
            playing = true
        }
    }
    func seek(_ seconds: Double) {
        time = seconds
        player?.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
    }
    func stop() {
        player?.pause()
        if let observer { player?.removeTimeObserver(observer) }
        observer = nil
        player = nil
    }
    func save() async {
        guard let localURL, !saving else { return }
        saving = true
        saved = false
        error = nil
        defer { saving = false }
        let permission = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard permission == .authorized || permission == .limited else { error = L10n.text("ui.photoPermission"); return }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: localURL)
            }
            saved = true
            Analytics.shared.track(.videoSaved)
        } catch { self.error = L10n.text("errors.save") }
    }
}
