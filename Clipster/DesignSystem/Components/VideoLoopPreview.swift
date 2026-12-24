import SwiftUI
import AVKit
import Observation

@MainActor
@Observable
final class LoopPlayer {
    let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    var muted = true { didSet { player.isMuted = muted } }
    var paused = false { didSet { paused ? player.pause() : player.play() } }
    init(url: URL, muted: Bool = true) {
        self.muted = muted
        player.isMuted = muted
        let item = AVPlayerItem(url: url)
        looper = AVPlayerLooper(player: player, templateItem: item)
        player.play()
    }
}

struct PlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    var fill = true
    final class Surface: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> Surface { Surface() }
    func updateUIView(_ uiView: Surface, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }
    static func dismantleUIView(_ uiView: Surface, coordinator: ()) { uiView.playerLayer.player = nil }
}

struct VideoLoopPreview: View {
    let url: URL
    var badge: String = ""
    @State private var playback: LoopPlayer?
    @State private var feedbackID = 0
    @State private var showingPlaybackFeedback = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var body: some View {
        ZStack {
            if let playback {
                Button {
                    playback.paused.toggle()
                    showingPlaybackFeedback = true
                    feedbackID += 1
                } label: {
                    PlayerSurface(player: playback.player)
                        .overlay {
                            if showingPlaybackFeedback {
                                Image(systemName: playback.paused ? "pause.fill" : "play.fill")
                                    .font(.system(size: 28, weight: .semibold)).foregroundStyle(.white.opacity(0.85))
                                    .frame(width: 64, height: 64).background(.black.opacity(0.4), in: Circle())
                                    .accessibilityHidden(true)
                            }
                        }
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityLabel(L10n.text(playback.paused ? "ui.play" : "ui.pause"))
                VStack {
                    Spacer(minLength: 0)
                    HStack(alignment: .center) {
                        Text(badge).font(Typography.badge).monospacedDigit().foregroundStyle(.white)
                            .padding(.horizontal, 10).padding(.vertical, 7)
                            .background(.black.opacity(0.55), in: Capsule())
                        Spacer(minLength: 8)
                        Button { playback.muted.toggle() } label: {
                            Image(systemName: playback.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                .frame(width: 28, height: 28).background(.black.opacity(0.55), in: Circle())
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityLabel(L10n.text(playback.muted ? "ui.unmute" : "ui.mute"))
                    }
                }.padding(8)
            }
        }
        .background(Theme.elevated)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .task(id: url) {
            playback?.player.pause()
            let next = LoopPlayer(url: url)
            next.paused = reduceMotion
            playback = next
        }
        .task(id: feedbackID) {
            guard showingPlaybackFeedback else { return }
            do { try await Task.sleep(for: .milliseconds(400)) } catch { return }
            showingPlaybackFeedback = false
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, playback?.paused == false { playback?.player.play() }
            else { playback?.player.pause() }
        }
        .onDisappear { playback?.player.pause() }
    }
}
