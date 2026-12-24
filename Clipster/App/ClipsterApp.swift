import SwiftUI

@MainActor
final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String,
                     completionHandler: @escaping () -> Void) {
        #if DEBUG
        if DebugUIScreen.current != nil { completionHandler(); return }
        #endif
        guard identifier == BackgroundUploader.identifier else { completionHandler(); return }
        BackgroundEvents.shared.register(completionHandler)
        BackgroundUploader.shared.reconnect()
    }
}

@main
struct ClipsterApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @State private var model: VideosViewModel
    @State private var openTracked = false
    init() {
        #if DEBUG
        if let screen = DebugUIScreen.current {
            _model = State(initialValue: screen.makeModel())
            return
        }
        #endif
        let testing = NSClassFromString("XCTestCase") != nil
            || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
            || ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
        let api: any ClipsterAPIClientProtocol
        if testing { api = MockClipsterAPIClient(.empty, delay: .zero) }
        else {
            BackgroundUploader.shared.reconnect()
            api = ClipsterAPIClient(credentials: CredentialStore(store: KeychainStore()))
        }
        _model = State(initialValue: VideosViewModel(api: api, defaults: testing ? nil : .standard))
    }
    var body: some Scene {
        WindowGroup {
            rootView.tint(Theme.accent).preferredColorScheme(.dark)
                .task(id: scenePhase) {
                    #if DEBUG
                    guard DebugUIScreen.current == nil else { return }
                    #endif
                    if scenePhase == .active { await model.run() }
                }
                // Once per launch or return from background, not after every system alert.
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .background { openTracked = false }
                    else if phase == .active, !openTracked { openTracked = true; Analytics.shared.track(.appOpen) }
                }
        }
    }
    @ViewBuilder private var rootView: some View {
        #if DEBUG
        if let screen = DebugUIScreen.current {
            DebugUIScreenView(screen: screen, model: model)
                .environment(\.openURL, OpenURLAction { _ in .discarded })
        } else {
            VideosView(model: model)
        }
        #else
        VideosView(model: model)
        #endif
    }
}
