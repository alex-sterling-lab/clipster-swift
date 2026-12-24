import SwiftUI

struct StylePreviewCard: View {
    let style: EditingStyle
    let selected: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Theme.stylePreview)
                    Image(systemName: "person.crop.rectangle.fill").font(.system(size: 38)).foregroundStyle(Theme.secondary.opacity(0.5))
                        .frame(maxHeight: .infinity)
                    if style == .clean {
                        Text(L10n.text("ui.styleSample.clean")).font(.system(size: 9, weight: .semibold))
                            .lineLimit(3).minimumScaleFactor(0.6).multilineTextAlignment(.center).padding(.horizontal, 3)
                            .fixedSize(horizontal: false, vertical: true).padding(4)
                            .background(.ultraThinMaterial, in: Capsule()).padding(.horizontal, 4).padding(.bottom, 6)
                    } else if style == .words {
                        Text(L10n.text("ui.styleSample.words").replacingOccurrences(of: " ", with: "\n"))
                            .font(.system(size: 13, weight: .black)).foregroundStyle(.white)
                            .lineLimit(2).minimumScaleFactor(0.6).multilineTextAlignment(.center)
                            .frame(maxWidth: .infinity).padding(.horizontal, 6).padding(.bottom, 8)
                    } else {
                        HStack(spacing: 5) { Image(systemName: "sparkles"); Image(systemName: "waveform"); Image(systemName: "captions.bubble.fill") }
                            .font(.caption).padding(6).background(.ultraThinMaterial, in: Capsule()).padding(5)
                    }
                }.frame(height: 66).accessibilityHidden(true)
                Text(style.title).font(.subheadline.weight(.semibold)).foregroundStyle(.white)
            }
            .padding(10).frame(maxWidth: .infinity, minHeight: 114)
            .background(Theme.surface,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(selected ? Theme.accent : Theme.stroke, lineWidth: selected ? 2 : 1) }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white).padding(4).background(Theme.elevated, in: Circle())
                        .padding(12).accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain).accessibilityLabel(style.title + ". " + style.hint)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }
}
