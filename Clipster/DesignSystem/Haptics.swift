import SwiftUI

struct CTAFeedback: ViewModifier {
    let trigger: Int
    func body(content: Content) -> some View {
        content.sensoryFeedback(.impact(weight: .medium), trigger: trigger)
    }
}
