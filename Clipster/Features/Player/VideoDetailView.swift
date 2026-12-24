import SwiftUI
import AVKit

struct VideoDetailView: View {
    let project: VideoProject
    let model: VideosViewModel
    @State private var playback = VideoDetailViewModel()
    @State private var showingEdit = false
    @State private var confirmingDelete = false
    @State private var confirmingStyle = false
    @State private var preparingSource = false
    @State private var reeditMedia: SelectedMedia?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 16) {
                    ZStack {
                        Theme.elevated
                        if let player = playback.player {
                            PlayerSurface(player: player, fill: false)
                            Button { playback.toggle() } label: {
                                Color.clear.contentShape(Rectangle())
                                    .overlay { if !playback.playing { Image(systemName: "play.fill").font(.largeTitle).foregroundStyle(.white) } }
                            }.buttonStyle(.plain).accessibilityLabel(L10n.text(playback.playing ? "ui.pause" : "ui.play"))
                        } else { ShimmerView() }
                    }
                    .frame(height: max(200, proxy.size.height - 100))
                    .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                    HStack {
                        Text(MediaTime.string(playback.time)).monospacedDigit().font(.caption)
                        Slider(value: Binding(get: { playback.time }, set: { playback.seek($0) }), in: 0...max(1, playback.duration))
                            .tint(Theme.accent).accessibilityLabel(L10n.text("ui.scrubber"))
                        Text(MediaTime.string(playback.duration)).monospacedDigit().font(.caption)
                    }
                    if let error = playback.error {
                        ErrorBanner(text: error)
                        if playback.player == nil {
                            Button(L10n.text("common.retry")) { Task { await playback.load(project: project, store: model.mediaStore) } }.frame(minHeight: 44)
                        }
                    }
                    if preparingSource { ProgressView(L10n.text("ui.preparing")) }
                }.padding(.horizontal, 20).padding(.bottom, 16)
            }
        }
        .background(Theme.background).navigationTitle(project.displayTitle).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button { showingEdit = true } label: { Label(L10n.text("result.edit"), systemImage: "captions.bubble") }
                    Button { confirmingStyle = true } label: { Label(L10n.text("ui.reedit"), systemImage: "wand.and.stars") }
                    Button(role: .destructive) { confirmingDelete = true } label: { Label(L10n.text("ui.delete"), systemImage: "trash") }
                } label: { Image(systemName: "ellipsis").frame(width: 44, height: 44) }
                    .accessibilityLabel(L10n.text("ui.more"))
            }
        }
        .safeAreaInset(edge: .bottom) {
            StickyBar {
                HStack(spacing: 16) {
                    PrimaryButton(title: L10n.text("result.save"), symbol: "square.and.arrow.down", busy: playback.saving) {
                        Task { await playback.save() }
                    }.disabled(playback.localURL == nil)
                    if let url = playback.localURL {
                        ShareLink(item: url) { Image(systemName: "square.and.arrow.up").frame(width: 54, height: 54).background(Theme.elevated, in: RoundedRectangle(cornerRadius: 16, style: .continuous)) }
                            .accessibilityLabel(L10n.text("result.share"))
                            // ShareLink has no completion callback: this counts opening the share sheet.
                            .simultaneousGesture(TapGesture().onEnded { Analytics.shared.track(.videoShared) })
                    }
                }
            }
        }
        .task { await playback.load(project: project, store: model.mediaStore) }
        .onDisappear { playback.stop() }
        .onChange(of: showingEdit) { _, shown in
            if shown { playback.player?.pause(); playback.playing = false }
        }
        .onChange(of: reeditMedia?.id) { _, media in
            if media != nil { playback.player?.pause(); playback.playing = false }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active, playback.playing { playback.player?.play() }
            else { playback.player?.pause() }
        }
        .sheet(isPresented: $showingEdit) { EditVideoSheet(project: project, model: model) { dismiss() } }
        .sheet(item: $reeditMedia) { media in NavigationStack { NewVideoView(model: model, initialMedia: media, style: project.style) } }
        .confirmationDialog(L10n.text("ui.delete"), isPresented: $confirmingDelete, titleVisibility: .visible) {
            Button(L10n.text("ui.hide"), role: .destructive) { model.hide(project); dismiss() }
            Button(L10n.text("ui.cancel"), role: .cancel) {}
        } message: { Text(L10n.text("ui.deleteHint")) }
        .confirmationDialog(L10n.text("ui.reedit"), isPresented: $confirmingStyle, titleVisibility: .visible) {
            Button(L10n.text("ui.continue")) { prepareReedit() }
            Button(L10n.text("ui.cancel"), role: .cancel) {}
        } message: { Text(L10n.text("ui.reeditHint")) }
        .overlay(alignment: .top) {
            if playback.saved {
                Label(L10n.text("result.saved"), systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.semibold)).foregroundStyle(Theme.success)
                    .padding(14).background(.ultraThinMaterial, in: Capsule()).padding(.top, 12)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
        .task(id: playback.saved) {
            guard playback.saved else { return }
            do { try await Task.sleep(for: .seconds(3)); playback.saved = false } catch { }
        }
        .sensoryFeedback(.success, trigger: playback.saved) { _, value in value }
    }
    private func prepareReedit() {
        guard !preparingSource else { return }
        preparingSource = true
        Task {
            defer { preparingSource = false }
            do {
                let original = try await model.mediaStore.file(path: project.originalURL)
                let folder = try MediaFiles.directory("SelectedMedia")
                let copy = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension("mp4")
                try FileManager.default.copyItem(at: original, to: copy)
                reeditMedia = try await MediaInspector().inspect(copy)
            } catch { playback.error = error.localizedDescription }
        }
    }
}

#Preview("Finished video") { NavigationStack { VideoDetailView(project: MockClipsterAPIClient.sample(), model: .preview()) }.preferredColorScheme(.dark) }
