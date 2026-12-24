import SwiftUI

struct VideosView: View {
    @Bindable var model: VideosViewModel
    @State private var showingNewVideo = false
    @State private var selectedProject: VideoProject?
    @State private var showingProcessing = false
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let error = model.uploadError ?? model.error {
                        ErrorBanner(text: error)
                        Button(L10n.text("common.retry")) { Task { await model.refresh() } }.tint(Theme.secondary).frame(minHeight: 44)
                    }
                    if model.busyUploads {
                        Button { showingProcessing = true } label: {
                            VStack(alignment: .leading, spacing: 8) {
                                Label(L10n.text("ui.step.upload"), systemImage: "arrow.up.circle")
                                if model.uploading { ProgressView(value: model.uploadProgress).tint(Theme.secondary) }
                                else { Text(L10n.text("ui.backgroundUpload")).font(.subheadline) }
                            }.padding().frame(maxWidth: .infinity, alignment: .leading).background(Theme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }.buttonStyle(.plain)
                    }
                    if model.isLoading { VideosSkeletonGrid() }
                    else if model.visibleProjects.isEmpty { EmptyVideosView() }
                    else {
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 14), GridItem(.flexible())], spacing: 16) {
                            ForEach(model.visibleProjects) { project in
                                VideoGridCard(project: project, mediaStore: model.mediaStore) {
                                    if project.state == .done { selectedProject = project }
                                    else { model.activeJobID = project.id; showingProcessing = true }
                                } retry: { Task { await model.retry(project) } }
                            }
                        }
                    }
                }.padding(20).frame(maxWidth: 760).frame(maxWidth: .infinity)
            }
            .contentMargins(.bottom, 24, for: .scrollContent)
            .background(Theme.background).navigationTitle(L10n.text("common.videos"))
            .refreshable { await model.refresh() }
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    QuotaPillView(quota: model.quota, includesKey: true) { model.showingKey = true }
                }
            }
            .safeAreaInset(edge: .bottom) {
                StickyBar { PrimaryButton(title: L10n.text("ui.newVideo"), symbol: "plus") { showingNewVideo = true } }
            }
            .sheet(isPresented: $model.showingKey) { AccessKeySheetView(model: model) }
            .sheet(isPresented: $showingNewVideo) { NavigationStack { NewVideoView(model: model) } }
            .sheet(isPresented: $showingProcessing) { ProcessingSheetView(model: model) }
            .navigationDestination(item: $selectedProject) { project in VideoDetailView(project: project, model: model) }
            .sensoryFeedback(.success, trigger: model.successCount)
        }
    }
}

#Preview("Videos — loading") { VideosView(model: .preview(loading: true)).preferredColorScheme(.dark) }
#Preview("Videos — empty") { VideosView(model: .preview(empty: true)).preferredColorScheme(.dark) }
#Preview("Videos — grid and failed job") { VideosView(model: .preview()).preferredColorScheme(.dark) }
#Preview("Videos — network error") { VideosView(model: .preview(empty: true, failed: true)).preferredColorScheme(.dark) }
