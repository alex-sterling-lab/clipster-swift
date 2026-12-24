import SwiftUI

struct VideoGridCard: View {
    let project: VideoProject
    let mediaStore: ProjectMediaStore
    let open: () -> Void
    let retry: () -> Void
    @State private var thumbnail: Data?
    var body: some View {
        VStack(spacing: 0) {
            Button(action: open) {
                ZStack {
                    Theme.elevated
                    if let thumbnail, let image = UIImage(data: thumbnail) {
                        GeometryReader { proxy in
                            Image(uiImage: image).resizable().scaledToFill().frame(width: proxy.size.width, height: proxy.size.height).clipped()
                        }.blur(radius: project.state.terminal ? 0 : 6)
                    } else if project.state.terminal {
                        Image(systemName: project.style.symbol).font(.largeTitle).foregroundStyle(Theme.secondary)
                    }
                    LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: .center, endPoint: .bottom)
                    VStack {
                        HStack {
                            Text(project.style.title).font(Typography.badge).padding(.horizontal, 10).padding(.vertical, 6)
                                .background(.ultraThinMaterial, in: Capsule())
                            Spacer(minLength: 0)
                        }
                        Spacer()
                        if !project.state.terminal {
                            ZStack {
                                Circle().stroke(.white.opacity(0.15), lineWidth: 4)
                                Circle().trim(from: 0, to: project.fraction).stroke(Theme.secondary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                                Text(project.fraction, format: .percent.precision(.fractionLength(0))).font(.caption).monospacedDigit()
                            }.frame(width: 56, height: 56).padding(.bottom, 6)
                            Text(project.stage.label).font(.caption).multilineTextAlignment(.center)
                        } else if project.state == .error {
                            Label(L10n.text("ui.failed"), systemImage: "exclamationmark.triangle.fill").foregroundStyle(Theme.error).font(.caption.bold())
                        }
                        HStack { Spacer(); Text(project.durationLabel).font(Typography.badge).monospacedDigit() }.padding(.top, 8)
                    }.padding(12)
                }
                .aspectRatio(9 / 16, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(project.displayTitle + ". " + project.stage.label + ". " + project.durationLabel)
            if project.state == .error {
                Button(action: retry) { Label(L10n.text("common.retry"), systemImage: "arrow.clockwise") }
                    .font(.subheadline).tint(Theme.secondary).frame(minHeight: 44)
            }
        }
        .task(id: project.state) { thumbnail = await mediaStore.thumbnail(project) }
    }
}
