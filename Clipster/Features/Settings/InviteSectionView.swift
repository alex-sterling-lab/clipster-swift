import SwiftUI

/// Trial keys only: the server answers 404 for paid keys and the section stays hidden.
struct InviteSectionView: View {
    let model: VideosViewModel
    @State private var status: InviteStatus?
    @State private var code = ""
    @State private var busy = false
    @State private var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let status {
                Text(L10n.text("invite.title", ["bonus": "\(status.bonus)"])).font(.headline)
                Text(L10n.text("invite.how", ["bonus": "\(status.bonus)"])).font(.subheadline).foregroundStyle(Theme.secondary)
                HStack {
                    Text(status.code).font(.system(.title2, design: .monospaced).weight(.semibold)).textSelection(.enabled)
                    Spacer()
                    ShareLink(item: L10n.text("invite.message", ["code": status.code, "url": status.url.absoluteString])) {
                        Label(L10n.text("invite.share"), systemImage: "square.and.arrow.up")
                    }.tint(Theme.accent).frame(minHeight: 44)
                        .simultaneousGesture(TapGesture().onEnded { Analytics.shared.track(.inviteShared) })
                }
                Text(L10n.text("invite.count", ["invited": "\(status.invited)", "max": "\(status.max)"]))
                    .font(.caption).foregroundStyle(Theme.secondary).monospacedDigit()
                if status.canRedeem {
                    HStack {
                        TextField(L10n.text("invite.friendCode"), text: $code)
                            .font(.system(.body, design: .monospaced)).textInputAutocapitalization(.characters)
                            .autocorrectionDisabled().submitLabel(.go).onSubmit { redeem() }
                        Button(L10n.text("invite.apply")) { redeem() }.tint(Theme.accent).frame(minHeight: 44)
                            .disabled(busy || code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                if status.pending {
                    Label(L10n.text("invite.pending", ["bonus": "\(status.bonus)"]), systemImage: "clock")
                        .font(.subheadline).foregroundStyle(Theme.success)
                }
                if let error { ErrorBanner(text: error) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(status == nil ? 0 : 16)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
        .task { status = try? await model.api.invite() }
    }
    private func redeem() {
        guard !busy, !code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do {
                status = try await model.api.redeemInvite(code)
                Analytics.shared.track(.inviteRedeemed)
            } catch { self.error = error.localizedDescription }
        }
    }
}
