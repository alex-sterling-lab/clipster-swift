import SwiftUI

struct AccessKeySheetView: View {
    let model: VideosViewModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var key = ""
    @State private var busy = false
    @State private var error: String?
    @State private var activated = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Text(L10n.text("key.accessKey")).font(Typography.title)
                    Spacer()
                    Button { dismiss() } label: {
                        Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.secondary)
                            .frame(width: 28, height: 28).background(Theme.elevated, in: Circle())
                            .frame(width: 44, height: 44).contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityLabel(L10n.text("ui.close"))
                }
                VStack(alignment: .leading, spacing: 12) {
                    Text(model.quota?.label ?? L10n.text("ui.quotaUnknown")).font(.headline).monospacedDigit()
                    ProgressView(value: model.quota?.fraction ?? 0).tint(Theme.accent)
                }.padding(16).background(Theme.elevated, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                InviteSectionView(model: model).id(model.quota?.kind)
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        TextField(L10n.text("common.keyPlaceholder"), text: $key)
                            .font(.system(.body, design: .monospaced)).textInputAutocapitalization(.characters)
                            .autocorrectionDisabled().privacySensitive().accessibilityLabel(L10n.text("key.accessKey"))
                            .submitLabel(.go).onSubmit { activate() }
                        PasteButton(payloadType: String.self) { values in if let first = values.first { key = first } }
                            .labelStyle(.iconOnly).buttonBorderShape(.capsule).tint(Theme.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                            .accessibilityLabel(L10n.text("ui.paste"))
                    }.padding(12).background(Theme.elevated, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                if model.busyUploads { ErrorBanner(text: L10n.text("ui.waitUpload")) }
                if let error { ErrorBanner(text: error) }
                if activated { Label(L10n.text("ui.activated"), systemImage: "checkmark.circle.fill").foregroundStyle(Theme.success) }
                PrimaryButton(title: L10n.text("ui.activate"), symbol: "key.fill", busy: busy, neutralWhenDisabled: true) { activate() }
                    .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || model.busyUploads)
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.text("ui.needKey")).foregroundStyle(Theme.secondary)
                    Link(destination: whatsappURL) {
                        Label(L10n.text("ui.messageWhatsApp"), systemImage: "message.fill").foregroundStyle(.white)
                    }.frame(minHeight: 44)
                        .environment(\.openURL, OpenURLAction { url in
                            Analytics.shared.track(.whatsappTapped)
                            openURL(url)
                            return .handled
                        })
                }.font(.subheadline)
                Text(L10n.text("ui.version", ["version": Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.0"]))
                    .font(.caption).foregroundStyle(Theme.secondary).frame(maxWidth: .infinity)
            }.padding(24).padding(.bottom, 16)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onAppear { Analytics.shared.track(.keySheetOpened) }
        .background(Theme.surface).presentationDetents([.large]).presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: activated) { _, value in value }
    }
    private var whatsappURL: URL {
        let digits = (model.quota?.whatsapp ?? "971500000000").filter(\.isNumber)
        var components = URLComponents(string: "https://wa.me/\(digits)")!
        components.queryItems = [URLQueryItem(name: "text", value: L10n.text("whatsapp.message"))]
        return components.url!
    }
    private func activate() {
        guard !busy, !model.busyUploads, !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        busy = true
        error = nil
        activated = false
        Task {
            defer { busy = false }
            do { try await model.activate(key); key = ""; activated = true; Analytics.shared.track(.keyActivated) }
            catch { self.error = error.localizedDescription }
        }
    }
}

#Preview("Access key") { AccessKeySheetView(model: .preview()).preferredColorScheme(.dark) }
#Preview("No credits") {
    let model = VideosViewModel.preview()
    model.quota = UserQuota(kind: "trial", left: 0, total: 3, maxSeconds: 120, whatsapp: nil)
    return AccessKeySheetView(model: model).preferredColorScheme(.dark)
}
