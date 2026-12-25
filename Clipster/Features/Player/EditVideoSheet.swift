import SwiftUI

struct EditVideoSheet: View {
    let project: VideoProject
    let model: VideosViewModel
    let onApplied: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var original: VideoProject?
    @State private var title = ""
    @State private var lines: [CaptionLine] = []
    @State private var error: String?
    @State private var busy = true
    @State private var confirmingReset = false

    var body: some View {
        NavigationStack {
            Form {
                if let error { ErrorBanner(text: error) }
                Section(L10n.text("edit.heading")) {
                    TextField(L10n.text("edit.placeholder"), text: $title, axis: .vertical)
                    Text("\(title.unicodeScalars.count)/80").font(.caption).monospacedDigit().foregroundStyle(Theme.secondary)
                }
                Section(L10n.text("edit.captions", ["count": "\(lines.count)"])) {
                    if lines.isEmpty { Text(L10n.text("edit.noCaptions")).foregroundStyle(Theme.secondary) }
                    ForEach($lines) { $line in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(L10n.text("edit.line", ["number": "\(line.i + 1)"])).font(.caption).foregroundStyle(Theme.secondary)
                            TextField(L10n.text("edit.line", ["number": "\(line.i + 1)"]), text: $line.text, axis: .vertical)
                            Text("\(line.text.unicodeScalars.count)/60").font(.caption).monospacedDigit().foregroundStyle(Theme.secondary)
                        }
                    }
                }
                Button(L10n.text("edit.reset")) { confirmingReset = true }.disabled(original == nil || busy)
                Text(L10n.text("edit.rebuildDescription")).font(.footnote).foregroundStyle(Theme.secondary)
            }
            .scrollContentBackground(.hidden).background(Theme.background)
            .navigationTitle(L10n.text("edit.title")).navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(L10n.text("ui.close")) { dismiss() } } }
            .safeAreaInset(edge: .bottom) {
                StickyBar { PrimaryButton(title: L10n.text("edit.submit"), busy: busy) { apply() }.disabled(original == nil || !hasChanges) }
            }
            .task {
                defer { busy = false }
                do {
                    let full = try await model.api.job(project.id); original = full; reset()
                    #if DEBUG
                    // Screenshot fixture: one pending change, so the rebuild button is active.
                    if DebugUIScreen.current == .shotEdit, !lines.isEmpty { lines[0].text += "!" }
                    #endif
                }
                catch { self.error = error.localizedDescription }
            }
            .confirmationDialog(L10n.text("edit.resetTitle"), isPresented: $confirmingReset, titleVisibility: .visible) {
                Button(L10n.text("edit.confirmReset"), role: .destructive) { reset() }
                Button(L10n.text("edit.keep"), role: .cancel) {}
            } message: { Text(L10n.text("edit.resetDescription")) }
        }
    }
    private var bodyChanges: EditBody {
        let previous = original?.lines ?? []
        let changes = lines.filter { line in previous.first(where: { $0.i == line.i })?.text != line.text }
            .map { EditBody.Line(i: $0.i, text: $0.text) }
        let changedTitle = title != (original?.title ?? "") ? title : nil
        return EditBody(title: changedTitle, lines: changes.isEmpty ? nil : changes)
    }
    private var hasChanges: Bool { bodyChanges.title != nil || bodyChanges.lines != nil }
    private func reset() { title = original?.title ?? ""; lines = original?.lines ?? []; error = nil }
    private func apply() {
        guard !busy else { return }
        busy = true
        error = nil
        Task {
            defer { busy = false }
            do { try await model.applyEdit(project, body: bodyChanges); dismiss(); onApplied() }
            catch { self.error = error.localizedDescription }
        }
    }
}

#Preview("Edit captions") { EditVideoSheet(project: MockClipsterAPIClient.sample(), model: .preview(), onApplied: {}).preferredColorScheme(.dark) }
