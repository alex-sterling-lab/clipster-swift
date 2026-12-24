import SwiftUI

struct QuotaPillView: View {
    let quota: UserQuota?
    var includesKey = false
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill").foregroundStyle(Theme.accent).accessibilityHidden(true)
                if let quota {
                    if let left = quota.left, let total = quota.total { Text("\(left)/\(total)").monospacedDigit() }
                    else { Image(systemName: "infinity") }
                } else { Text("—") }
                if includesKey {
                    Text("·").accessibilityHidden(true)
                    Image(systemName: "key.fill").accessibilityHidden(true)
                }
            }
            .font(Typography.badge)
            .foregroundStyle(Theme.secondary)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(Theme.elevated, in: Capsule())
            .frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(quota?.label ?? L10n.text("key.accessKey"))
        .accessibilityHint(L10n.text("key.accessKey"))
    }
}
