import SwiftUI

struct ProcessingSheetView: View {
    let model: VideosViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var glowing = false
    @State private var thumbnail: Data?
    private var project: VideoProject? { model.activeProject }
    private var currentStep: Int { model.uploading || model.restoredUploads > 0 ? 0 : (project?.stage.index ?? 1) }
    private var failed: Bool { project?.state == .error || (!model.busyUploads && project == nil && (model.uploadError != nil || model.error != nil)) }
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).fill(Theme.elevated)
                    if let data = thumbnail ?? model.uploadThumbnail, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill().frame(width: 100, height: 150).clipped()
                    } else { Image(systemName: "sparkles").font(.largeTitle).foregroundStyle(Theme.accent) }
                }
                .frame(width: 100, height: 150).clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .shadow(color: Theme.accent.opacity(glowing ? 0.28 : 0.08), radius: glowing ? 24 : 10)
                .accessibilityHidden(true)
                Text(L10n.text(project?.state == .done ? "ui.reelReady" : failed ? "ui.failed" : "ui.creating"))
                    .font(Typography.title).multilineTextAlignment(.center)
                VStack(spacing: 20) {
                    ForEach(Array(["ui.step.upload", "ui.step.listen", "ui.step.cut", "ui.step.polish"].enumerated()), id: \.offset) { index, key in
                        HStack(spacing: 14) {
                            Group {
                                if index < currentStep { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.success) }
                                else if index == currentStep, !failed { ProgressView().tint(Theme.accent) }
                                else { Image(systemName: "circle").foregroundStyle(Theme.secondary) }
                            }.frame(width: 24, height: 24)
                            Text(L10n.text(key)).font(.subheadline)
                            Spacer(minLength: 0)
                            if index == 0, model.uploading {
                                Text(model.uploadProgress, format: .percent.precision(.fractionLength(0))).monospacedDigit().font(.caption)
                            }
                        }
                    }
                }.padding(20).background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                if let project, failed {
                    ErrorBanner(text: project.code.flatMap { APIError.knownCodes.contains($0) ? L10n.text("errorCode.\($0)") : nil } ?? L10n.text("errors.montageFailed"))
                    Button(L10n.text("common.retry")) { Task { await model.retry(project) } }.frame(minHeight: 44)
                } else if let error = model.uploadError ?? model.error { ErrorBanner(text: error) }
                Text(L10n.text("ui.processingHint")).font(.footnote).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
                Button(L10n.text("ui.backVideos")) { dismiss() }.buttonStyle(.bordered).frame(minHeight: 44)
            }.padding(24).frame(maxWidth: 520).frame(maxWidth: .infinity)
        }
        .background(Theme.background).presentationDragIndicator(.visible)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { glowing = true }
        }
        .task(id: project?.id) { if let project { thumbnail = await model.mediaStore.thumbnail(project) } }
    }
}

#Preview("Processing — upload") {
    let model = VideosViewModel.preview()
    model.uploading = true
    model.uploadProgress = 0.42
    return ProcessingSheetView(model: model).preferredColorScheme(.dark)
}
#Preview("Processing — rendering") {
    let model = VideosViewModel.preview()
    model.activeJobID = "1111111111"
    return ProcessingSheetView(model: model).preferredColorScheme(.dark)
}
#Preview("Processing — error") {
    let model = VideosViewModel.preview()
    model.activeJobID = "2222222222"
    return ProcessingSheetView(model: model).preferredColorScheme(.dark)
}
#Preview("Processing — ready") {
    let model = VideosViewModel.preview()
    model.activeJobID = "0123456789"
    return ProcessingSheetView(model: model).preferredColorScheme(.dark)
}
