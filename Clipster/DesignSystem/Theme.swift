import SwiftUI

enum Theme {
    // Native editor palette from the brief. The separate light-only rule concerns web pages.
    static let background = Color(hex: 0x0B0B0E)
    static let surface = Color(hex: 0x16161B)
    static let elevated = Color(hex: 0x202028)
    static let stylePreview = LinearGradient(colors: [Color(hex: 0x1E1E26), Color(hex: 0x0E0E12)], startPoint: .top, endPoint: .bottom)
    static let stroke = Color.white.opacity(0.08)
    static let accent = Color(hex: 0xFF542E)
    static let gradient = LinearGradient(colors: [Color(hex: 0xFF6A3D), Color(hex: 0xFF4726)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let secondary = Color(hex: 0x9A9AA6)
    static let tertiary = Color(hex: 0x62626E)
    static let success = Color(hex: 0x30D158)
    static let warning = Color(hex: 0xFF9F0A)
    static let error = Color(hex: 0xFF453A)
    static let spring = Animation.spring(response: 0.35, dampingFraction: 0.82)
    static let cardRadius: CGFloat = 20
    static let buttonRadius: CGFloat = 16
}

private extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 255) / 255,
                  green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255, opacity: 1)
    }
}

struct StickyBar<Content: View>: View {
    @ViewBuilder let content: () -> Content
    var body: some View {
        content().padding(.horizontal, 20).padding(.top, 16).padding(.bottom, 8)
            .background(.ultraThinMaterial)
            .background(alignment: .top) {
                LinearGradient(colors: [.clear, Theme.background.opacity(0.9)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 24).offset(y: -24).allowsHitTesting(false)
            }
            .overlay(alignment: .top) { Theme.stroke.frame(height: 1) }
    }
}

struct ErrorBanner: View {
    let text: String
    var body: some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .font(.subheadline).foregroundStyle(Theme.warning)
            .padding(12).frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.warning.opacity(0.1), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .accessibilityAddTraits(.updatesFrequently)
    }
}
