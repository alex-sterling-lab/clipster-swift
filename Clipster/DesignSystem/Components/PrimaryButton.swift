import SwiftUI

struct PrimaryButton: View {
    let title: String
    var symbol = "sparkles"
    var busy = false
    var progress: Double?
    var neutralWhenDisabled = false
    let action: () -> Void
    @State private var feedback = 0
    @Environment(\.isEnabled) private var isEnabled
    var body: some View {
        Button {
            feedback += 1
            action()
        } label: {
            HStack(spacing: 10) {
                if busy { ProgressView().tint(.white) }
                else { Image(systemName: symbol).accessibilityHidden(true) }
                Text(title)
                if let progress { Text(progress, format: .percent.precision(.fractionLength(0))).monospacedDigit() }
            }
            .font(Typography.button).foregroundStyle(neutralWhenDisabled && !isEnabled ? Theme.tertiary : .white)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                RoundedRectangle(cornerRadius: Theme.buttonRadius, style: .continuous)
                    .fill(neutralWhenDisabled && !isEnabled ? AnyShapeStyle(Theme.elevated) : AnyShapeStyle(Theme.gradient))
            }
        }
        .buttonStyle(PressFeedbackStyle()).disabled(busy)
        .opacity(isEnabled || neutralWhenDisabled ? 1 : 0.45)
        .modifier(CTAFeedback(trigger: feedback))
    }
}

struct PressFeedbackStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.75 : 1)
    }
}
