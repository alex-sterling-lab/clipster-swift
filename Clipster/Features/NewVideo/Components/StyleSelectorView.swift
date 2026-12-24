import SwiftUI

struct StyleSelectorView: View {
    @Binding var selection: EditingStyle
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var typeSize
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L10n.text("ui.editingStyle")).font(.headline)
            if typeSize.isAccessibilitySize {
                VStack(spacing: 10) { cards }
            } else {
                HStack(spacing: 10) { cards }
            }
            Text(selection.hint).font(.footnote).foregroundStyle(Theme.secondary).frame(maxWidth: .infinity, alignment: .leading)
                .id(selection).transition(.opacity).frame(minHeight: 34, alignment: .topLeading)
        }
        .animation(reduceMotion ? nil : Theme.spring, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
    @ViewBuilder private var cards: some View {
        ForEach(EditingStyle.allCases) { style in
            StylePreviewCard(style: style, selected: selection == style) { selection = style }
        }
    }
}
