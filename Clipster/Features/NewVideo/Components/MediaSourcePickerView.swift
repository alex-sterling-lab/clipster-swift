import SwiftUI
import PhotosUI
import AVFoundation
import UniformTypeIdentifiers

struct MediaSourcePickerView: View {
    @Binding var item: PhotosPickerItem?
    let record: () -> Void
    var mediaSourcesEnabled = true
    var body: some View {
        VStack(spacing: 16) {
            PhotosPicker(selection: $item, matching: .videos, preferredItemEncoding: .current) {
                SourceCard(title: L10n.text("pick.photos"), subtitle: L10n.text("ui.photosHint"), symbol: "photo.on.rectangle.angled")
            }.buttonStyle(PressFeedbackStyle()).disabled(!mediaSourcesEnabled)
            Button(action: record) {
                SourceCard(title: L10n.text("ui.record"), subtitle: L10n.text("ui.cameraHint"), symbol: "video.fill")
            }.buttonStyle(PressFeedbackStyle()).disabled(!mediaSourcesEnabled)
            Text(L10n.text("ui.formatHint")).font(.footnote).foregroundStyle(Theme.secondary).padding(.top, 8)
        }
    }
}

private struct SourceCard: View {
    let title: String
    let subtitle: String
    let symbol: String
    var body: some View {
        HStack(spacing: 20) {
            Image(systemName: symbol).font(.title).foregroundStyle(Theme.secondary).frame(width: 48).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondary).accessibilityHidden(true)
        }.padding(24).frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous).stroke(Theme.stroke) }
    }
}

struct CameraPicker: UIViewControllerRepresentable {
    let result: @MainActor (Result<URL, any Error>) -> Void
    @Environment(\.dismiss) private var dismiss
    func makeCoordinator() -> Coordinator { Coordinator(owner: self) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.mediaTypes = [UTType.movie.identifier]
        controller.cameraCaptureMode = .video
        controller.videoMaximumDuration = 120
        controller.videoQuality = .typeHigh
        controller.delegate = context.coordinator
        return controller
    }
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    @MainActor
    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let owner: CameraPicker
        init(owner: CameraPicker) { self.owner = owner }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { owner.dismiss() }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            defer { owner.dismiss() }
            guard let source = info[.mediaURL] as? URL else { owner.result(.failure(APIError.local("errors.openCamera"))); return }
            do {
                let folder = try MediaFiles.directory("SelectedMedia")
                let target = folder.appendingPathComponent(UUID().uuidString).appendingPathExtension(source.pathExtension)
                try FileManager.default.copyItem(at: source, to: target)
                try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: target.path)
                owner.result(.success(target))
            } catch { owner.result(.failure(error)) }
        }
    }
}
