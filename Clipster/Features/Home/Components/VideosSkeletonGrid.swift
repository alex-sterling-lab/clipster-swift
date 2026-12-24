import SwiftUI

struct VideosSkeletonGrid: View {
    var body: some View {
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
            ForEach(0..<4) { _ in ShimmerView().aspectRatio(9 / 16, contentMode: .fit) }
        }
        .accessibilityElement(children: .ignore).accessibilityLabel(L10n.text("ui.loading"))
    }
}
