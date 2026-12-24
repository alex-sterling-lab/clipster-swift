import SwiftUI
import PhotosUI

struct SelectedVideoHeroView: View {
    let media: SelectedMedia
    @Binding var item: PhotosPickerItem?
    let record: () -> Void
    var mediaSourcesEnabled = true
    var body: some View {
        VideoLoopPreview(url: media.url, badge: media.durationLabel + " · " + media.sizeLabel)
            .overlay(alignment: .topTrailing) {
                Menu {
                    PhotosPicker(selection: $item, matching: .videos, preferredItemEncoding: .current) {
                        Label(L10n.text("pick.photos"), systemImage: "photo.on.rectangle")
                    }.disabled(!mediaSourcesEnabled)
                    Button(action: record) { Label(L10n.text("ui.record"), systemImage: "video.fill") }.disabled(!mediaSourcesEnabled)
                } label: {
                    Label(L10n.text("ui.replace"), systemImage: "arrow.triangle.2.circlepath")
                        .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                        .padding(.horizontal, 10).frame(height: 28)
                        .background(Color.black.opacity(0.55), in: Capsule())
                        .background(.ultraThinMaterial, in: Capsule())
                        .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }.padding(8).accessibilityLabel(L10n.text("ui.replace"))
            }
    }
}
