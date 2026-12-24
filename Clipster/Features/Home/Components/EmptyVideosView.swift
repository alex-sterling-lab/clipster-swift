import SwiftUI

struct EmptyVideosView: View {
    var body: some View {
        VStack(spacing: 24) {
            ZStack {
                ForEach(Array(EditingStyle.allCases.enumerated()), id: \.element.id) { index, style in
                    Image(systemName: index == 1 ? "captions.bubble.fill" : style.symbol).font(.system(size: 38)).foregroundStyle(Theme.secondary)
                        .frame(width: 105, height: 140).background(Theme.elevated, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay { RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Theme.stroke) }
                        .rotationEffect(.degrees(Double(index - 1) * 13))
                        .offset(x: CGFloat(index - 1) * 88, y: index == 1 ? -20 : 4)
                        .zIndex(index == 1 ? 1 : 0)
                }
            }.frame(height: 180).accessibilityHidden(true)
            Text(L10n.text("ui.welcome.title")).font(Typography.hero).multilineTextAlignment(.center)
            Text(L10n.text("ui.welcome.subtitle")).font(.body).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
            ViewThatFits(in: .horizontal) {
                HStack { badges }.frame(minWidth: 350)
                VStack(spacing: 8) { badges }
            }
        }
        .frame(maxWidth: 480).fixedSize(horizontal: false, vertical: true)
        .padding(.top, 16).padding(.bottom, 24)
    }
    @ViewBuilder private var badges: some View {
        badge("ui.badge.duration", symbol: "timer")
        badge("ui.badge.captions", symbol: "captions.bubble")
        badge("ui.badge.styles", symbol: "sparkles")
    }
    private func badge(_ key: String, symbol: String) -> some View {
        Label(L10n.text(key), systemImage: symbol).font(.caption).foregroundStyle(Theme.secondary)
            .padding(.horizontal, 10).padding(.vertical, 8).background(Theme.elevated, in: Capsule())
    }
}
