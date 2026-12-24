import SwiftUI
import PhotosUI
import AVFoundation

struct NewVideoView: View {
    let model: VideosViewModel
    var mediaSourcesEnabled = true
    @State private var editor: NewVideoViewModel
    @State private var pickedItem: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var showingProcessing = false
    @State private var showingKey = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(model: VideosViewModel, initialMedia: SelectedMedia? = nil, style: EditingStyle = .clean, mediaSourcesEnabled: Bool = true) {
        self.model = model
        #if DEBUG
        self.mediaSourcesEnabled = mediaSourcesEnabled && DebugUIScreen.current == nil
        #else
        self.mediaSourcesEnabled = mediaSourcesEnabled
        #endif
        _editor = State(initialValue: NewVideoViewModel(media: initialMedia, style: style))
    }
    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 12) {
                    if let media = editor.media {
                        SelectedVideoHeroView(media: media, item: $pickedItem, record: record, mediaSourcesEnabled: mediaSourcesEnabled)
                            // 220 pt: style selector, hint and paddings below the preview.
                            .frame(height: min(460, max(220, proxy.size.height - 220)))
                            .transition(.opacity.combined(with: .scale(scale: 0.97)))
                        if media.duration > (model.quota?.clipLimit ?? 120) { ErrorBanner(text: L10n.text("ui.tooLong")) }
                        StyleSelectorView(selection: $editor.style)
                    } else {
                        VStack(spacing: 24) {
                            Text(L10n.text("ui.chooseSubtitle")).foregroundStyle(Theme.secondary)
                                .multilineTextAlignment(.center)
                            MediaSourcePickerView(item: $pickedItem, record: record, mediaSourcesEnabled: mediaSourcesEnabled)
                        }
                    }
                    if editor.inspecting { ProgressView(L10n.text("ui.checkingVideo")).tint(Theme.secondary).frame(minHeight: 44) }
                    if let error = editor.error { ErrorBanner(text: error) }
                }.padding(.horizontal, 20).padding(.vertical, 12).frame(maxWidth: 620)
                    .frame(maxWidth: .infinity).frame(minHeight: proxy.size.height, alignment: editor.media == nil ? .center : .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background(Theme.background).navigationTitle(L10n.text("ui.newVideo")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button { dismiss() } label: {
                    Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.secondary)
                        .frame(width: 32, height: 32).background(Theme.elevated, in: Circle())
                        .frame(width: 44, height: 44).contentShape(Rectangle())
                }.buttonStyle(.plain).accessibilityLabel(L10n.text("ui.close"))
            }
            ToolbarItem(placement: .topBarTrailing) { QuotaPillView(quota: model.quota) { showingKey = true } }
        }
        .safeAreaInset(edge: .bottom) {
            if let media = editor.media {
                StickyBar {
                    PrimaryButton(title: L10n.text(model.quota?.exhausted == true ? "ui.unlock" : "ui.generate"),
                                  busy: model.uploading, progress: model.uploading ? model.uploadProgress : nil) {
                        if model.quota?.exhausted == true { Analytics.shared.track(.limitReached); showingKey = true }
                        else { model.generate(media: media, style: editor.style); showingProcessing = true }
                    }
                    .disabled(editor.inspecting || model.quota == nil || model.restoredUploads > 0 || media.duration > (model.quota?.clipLimit ?? 120))
                }
            }
        }
        .animation(reduceMotion ? nil : Theme.spring, value: editor.media != nil)
        .task(id: pickedItem) {
            guard mediaSourcesEnabled, let pickedItem else { return }
            do {
                if let file = try await pickedItem.loadTransferable(type: MovieFile.self) { await select(file.url, from: .photos) }
                else { editor.error = L10n.text("errors.openPhotos") }
            } catch is CancellationError { }
            catch { editor.error = L10n.text("errors.openPhotos") }
        }
        .fullScreenCover(isPresented: $showingCamera) {
            CameraPicker { result in
                switch result {
                case .success(let url): Task { await select(url, from: .camera) }
                case .failure: editor.error = L10n.text("errors.openCamera")
                }
            }.ignoresSafeArea()
        }
        .sheet(isPresented: $showingKey) { AccessKeySheetView(model: model) }
        .sheet(isPresented: $showingProcessing, onDismiss: { dismiss() }) { ProcessingSheetView(model: model) }
    }
    private func select(_ url: URL, from source: VideoSource) async {
        await editor.select(url)
        if editor.media?.url == url { Analytics.shared.track(.videoSelected(source)) }
    }
    private func record() {
        guard mediaSourcesEnabled else { return }
        Task {
            guard UIImagePickerController.isSourceTypeAvailable(.camera) else { editor.error = L10n.text("errors.openCamera"); return }
            let camera = await AVCaptureDevice.requestAccess(for: .video)
            let audio = await AVCaptureDevice.requestAccess(for: .audio)
            guard camera && audio else { editor.error = L10n.text("ui.cameraPermission"); return }
            showingCamera = true
        }
    }
}

#Preview("New — source") { NavigationStack { NewVideoView(model: .preview()) }.preferredColorScheme(.dark) }
#Preview("New — selected") {
    NavigationStack { NewVideoView(model: .preview(), initialMedia: .preview()) }.preferredColorScheme(.dark)
}
#Preview("New — over two minutes") {
    NavigationStack { NewVideoView(model: .preview(), initialMedia: .preview(duration: 125)) }.preferredColorScheme(.dark)
}
#Preview("New — no edits") {
    let model = VideosViewModel.preview()
    model.quota = UserQuota(kind: "trial", left: 0, total: 3, maxSeconds: 120, whatsapp: nil)
    return NavigationStack { NewVideoView(model: model, initialMedia: .preview()) }.preferredColorScheme(.dark)
}
